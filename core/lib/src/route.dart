/// Passage plan: waypoints, legs (rhumb line or great circle, on WGS-84 as an
/// ECDIS computes them), distance to go, ETAs; import and export of the
/// ECDIS route exchange format (RTZ, IEC 61174) and waypoint CSV.
library;

import 'geodesy.dart';
import 'sailings.dart';

enum LegType { rhumb, greatCircle }

class Waypoint {
  String name;
  double lat, lon;
  LegType leg; // the leg arriving at this waypoint
  double? speed; // planned speed on that leg, kn (null = route speed)
  double? xtd; // cross-track limit, nm
  double? turnRadius; // nm
  String remarks;
  Waypoint({required this.name, required this.lat, required this.lon, this.leg = LegType.rhumb, this.speed, this.xtd, this.turnRadius, this.remarks = ''});

  Position get position => Position(lat, lon);

  Map<String, Object?> toJson() => {
        'name': name, 'lat': lat, 'lon': lon, 'leg': leg.name,
        if (speed != null) 'speed': speed, if (xtd != null) 'xtd': xtd,
        if (turnRadius != null) 'radius': turnRadius, if (remarks.isNotEmpty) 'remarks': remarks,
      };
  factory Waypoint.fromJson(Map<String, dynamic> j) => Waypoint(
        name: j['name'] as String? ?? '',
        lat: (j['lat'] as num).toDouble(),
        lon: (j['lon'] as num).toDouble(),
        leg: LegType.values.asNameMap()[j['leg']] ?? LegType.rhumb,
        speed: (j['speed'] as num?)?.toDouble(),
        xtd: (j['xtd'] as num?)?.toDouble(),
        turnRadius: (j['radius'] as num?)?.toDouble(),
        remarks: j['remarks'] as String? ?? '',
      );
}

class LegResult {
  final int to; // index of the waypoint this leg arrives at
  final double course; // ° true (initial course for a great circle)
  final double distance; // nm
  final double total; // nm from the first waypoint
  final double toGo; // nm to the last waypoint, from this waypoint
  final double speed; // kn used
  final double hours; // steaming time of this leg
  final DateTime? eta; // at this waypoint
  const LegResult(this.to, this.course, this.distance, this.total, this.toGo, this.speed, this.hours, this.eta);
}

class RoutePlan {
  String name;
  final List<Waypoint> waypoints;
  double speed; // route speed, kn
  DateTime? etd; // UTC
  RoutePlan({required this.name, List<Waypoint>? waypoints, this.speed = 12, this.etd}) : waypoints = waypoints ?? [];

  /// Course and distance of the leg arriving at waypoint [i] (i >= 1).
  ({double course, double distance}) legTo(int i) {
    final a = waypoints[i - 1].position, b = waypoints[i].position;
    if (waypoints[i].leg == LegType.greatCircle) {
      final g = geodesicWgs84(a, b);
      return (course: g.initialCourse, distance: g.distance);
    }
    final r = rhumbWgs84(a, b);
    return (course: r.course, distance: r.distance);
  }

  /// All legs with running totals, distance to go and ETAs.
  List<LegResult> legs() {
    final raw = [for (var i = 1; i < waypoints.length; i++) legTo(i)];
    final sum = raw.fold<double>(0, (s, l) => s + l.distance);
    final out = <LegResult>[];
    var run = 0.0;
    var t = etd;
    for (var i = 0; i < raw.length; i++) {
      final v = waypoints[i + 1].speed ?? speed;
      final h = v > 0 ? raw[i].distance / v : 0.0;
      run += raw[i].distance;
      t = t?.add(Duration(seconds: (h * 3600).round()));
      out.add(LegResult(i + 1, raw[i].course, raw[i].distance, run, sum - run, v, h, t));
    }
    return out;
  }

  double get totalDistance => legs().fold<double>(0, (s, l) => s + l.distance);
  double get totalHours => legs().fold<double>(0, (s, l) => s + l.hours);

  /// Replace the great-circle leg arriving at [i] by rhumb-line legs through
  /// points every [everyNm] along it (how a GC track is steered in practice).
  void expandGreatCircle(int i, {double everyNm = 300}) {
    final a = waypoints[i - 1].position, b = waypoints[i].position;
    final pts = gcWaypoints(a, b, everyNm);
    final target = waypoints[i]..leg = LegType.rhumb;
    final extra = [
      for (var k = 1; k < pts.length - 1; k++)
        Waypoint(name: 'GC ${target.name} $k', lat: pts[k].lat, lon: pts[k].lon, speed: target.speed, xtd: target.xtd),
    ];
    waypoints.insertAll(i, extra);
  }

  Map<String, Object?> toJson() => {
        'navbookRoute': 1, 'name': name, 'speed': speed, if (etd != null) 'etd': etd!.toUtc().toIso8601String(),
        'waypoints': [for (final w in waypoints) w.toJson()],
      };
  factory RoutePlan.fromJson(Map<String, dynamic> j) => RoutePlan(
        name: j['name'] as String? ?? 'Route',
        speed: (j['speed'] as num?)?.toDouble() ?? 12,
        etd: j['etd'] == null ? null : DateTime.tryParse(j['etd'] as String),
        waypoints: [for (final w in (j['waypoints'] as List? ?? const [])) Waypoint.fromJson(Map<String, dynamic>.from(w as Map))],
      );
}

// ------------------------------------------------------------ positions as text

/// Reads positions the way they are written on board and by ECDIS exports:
/// 23-56.254'S, 23°56.254'S, 23 56.254 S, S23 56.254, -23.937566, 046-18.799W.
double? parseCoordinate(String text, {required bool isLat}) {
  var s = text.trim().toUpperCase();
  if (s.isEmpty) return null;
  var sign = 1.0;
  final hemi = RegExp(r'[NSEW]').firstMatch(s);
  if (hemi != null) {
    if (hemi.group(0) == 'S' || hemi.group(0) == 'W') sign = -1;
    s = s.replaceAll(RegExp(r'[NSEW]'), ' ');
  }
  s = s.replaceAll(RegExp("[°'\"′″,]"), ' ').trim();
  if (s.startsWith('-') && hemi == null) {
    sign = -1;
    s = s.substring(1);
  }
  final parts = s.split(RegExp(r'[\s\-]+')).where((p) => p.isNotEmpty).map(double.tryParse).toList();
  if (parts.isEmpty || parts.any((p) => p == null)) return null;
  double v;
  switch (parts.length) {
    case 1:
      v = parts[0]!;
    case 2:
      if (parts[1]! >= 60) return null;
      v = parts[0]! + parts[1]! / 60;
    case 3:
      if (parts[1]! >= 60 || parts[2]! >= 60) return null;
      v = parts[0]! + parts[1]! / 60 + parts[2]! / 3600;
    default:
      return null;
  }
  if (v > (isLat ? 90 : 180)) return null;
  return sign * v;
}

// ------------------------------------------------------------ RTZ (IEC 61174)

String _attr(String tag, String name) => RegExp('$name="([^"]*)"').firstMatch(tag)?.group(1) ?? '';
String _unesc(String s) => s.replaceAll('&amp;', '&').replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&quot;', '"').replaceAll('&apos;', "'");
String _esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

RoutePlan routeFromRtz(String xml) {
  final name = _unesc(_attr(RegExp(r'<routeInfo[^>]*>').firstMatch(xml)?.group(0) ?? '', 'routeName'));
  final wps = <Waypoint>[];
  for (final m in RegExp(r'<waypoint\b([^>]*)>(.*?)</waypoint>', dotAll: true).allMatches(xml)) {
    final body = m.group(2)!;
    final pos = RegExp(r'<position[^>]*>').firstMatch(body)?.group(0);
    if (pos == null) continue;
    final lat = double.tryParse(_attr(pos, 'lat')), lon = double.tryParse(_attr(pos, 'lon'));
    if (lat == null || lon == null) continue;
    final leg = RegExp(r'<leg[^>]*>').firstMatch(body)?.group(0) ?? '';
    final head = m.group(1)!;
    final xs = double.tryParse(_attr(leg, 'starboardXTD')), xp = double.tryParse(_attr(leg, 'portsideXTD'));
    wps.add(Waypoint(
      name: _unesc(_attr(head, 'name')),
      lat: lat,
      lon: lon,
      leg: _attr(leg, 'geometryType').toLowerCase() == 'orthodrome' ? LegType.greatCircle : LegType.rhumb,
      speed: double.tryParse(_attr(leg, 'speedMax')) ?? double.tryParse(_attr(leg, 'speedMin')),
      xtd: xs ?? xp,
      turnRadius: double.tryParse(_attr(head, 'radius')),
    ));
  }
  if (wps.length < 2) throw const FormatException('No route found in this file (needs at least 2 waypoints).');
  return RoutePlan(name: name.isEmpty ? 'Imported route' : name, waypoints: wps);
}

String routeToRtz(RoutePlan r) {
  final b = StringBuffer('<?xml version="1.0" encoding="UTF-8"?>\n<route version="1.0" xmlns="http://www.cirm.org/RTZ/1/0">\n')
    ..writeln('  <routeInfo routeName="${_esc(r.name)}" />')
    ..writeln('  <waypoints>');
  for (final (i, w) in r.waypoints.indexed) {
    b.writeln('    <waypoint id="${i + 1}" name="${_esc(w.name)}"${w.turnRadius == null ? '' : ' radius="${w.turnRadius}"'}>');
    b.writeln('      <position lat="${w.lat.toStringAsFixed(7)}" lon="${w.lon.toStringAsFixed(7)}" />');
    if (i > 0) {
      final x = w.xtd == null ? '' : ' starboardXTD="${w.xtd}" portsideXTD="${w.xtd}"';
      final s = w.speed == null ? '' : ' speedMax="${w.speed}"';
      b.writeln('      <leg geometryType="${w.leg == LegType.greatCircle ? 'Orthodrome' : 'Loxodrome'}"$x$s />');
    }
    b.writeln('    </waypoint>');
  }
  b
    ..writeln('  </waypoints>')
    ..writeln('</route>');
  return b.toString();
}

// ------------------------------------------------------------ CSV

/// Waypoint CSV as exported by ECDIS planning stations (name, LAT, LON, ...,
/// RL/GC), or a plain list of "name, lat, lon". Header lines are skipped.
RoutePlan routeFromCsv(String text) {
  String name = 'Imported route';
  final wps = <Waypoint>[];
  for (final line in text.split(RegExp(r'\r?\n'))) {
    final c = _splitCsv(line);
    if (c.length >= 2 && c[0].toLowerCase().startsWith('route name')) {
      name = c[1].isEmpty ? name : c[1];
      continue;
    }
    if (c.length < 3) continue;
    // name, lat, lon  or  number, name, lat, lon (PassPlan's own export)
    double? lat, lon;
    var k = 1;
    for (; k <= 2 && k + 1 < c.length; k++) {
      final hasHemi = RegExp(r'[NSns]').hasMatch(c[k]) || k == 1;
      lat = hasHemi ? parseCoordinate(c[k], isLat: true) : null;
      lon = parseCoordinate(c[k + 1], isLat: false);
      if (lat != null && lon != null) break;
    }
    if (lat == null || lon == null) continue;
    final gc = c.any((x) => x.toUpperCase() == 'GC');
    final nm = c[k - 1];
    wps.add(Waypoint(name: nm.isEmpty ? 'WP ${wps.length + 1}' : nm, lat: lat, lon: lon, leg: gc ? LegType.greatCircle : LegType.rhumb));
  }
  if (wps.length < 2) throw const FormatException('No waypoints found. Each line needs: name, latitude, longitude.');
  return RoutePlan(name: name, waypoints: wps);
}

/// Splits one CSV line; commas inside "quotes" stay in the cell.
List<String> _splitCsv(String line) {
  final out = <String>[];
  final cur = StringBuffer();
  var quoted = false;
  for (final ch in line.split('')) {
    if (ch == '"') {
      quoted = !quoted;
    } else if (!quoted && (ch == ',' || ch == ';' || ch == '\t')) {
      out.add(cur.toString().trim());
      cur.clear();
    } else {
      cur.write(ch);
    }
  }
  out.add(cur.toString().trim());
  return out;
}

String _dm(double v, bool isLat) {
  final a = v.abs();
  final d = a.floor();
  final mi = (a - d) * 60;
  return "${d.toString().padLeft(isLat ? 2 : 3, '0')}-${mi.toStringAsFixed(3).padLeft(6, '0')}'${isLat ? (v >= 0 ? 'N' : 'S') : (v >= 0 ? 'E' : 'W')}";
}

String routeToCsv(RoutePlan r) {
  final legs = r.legs();
  final b = StringBuffer('Route Name:,${r.name}\nWP,Name,LAT,LON,RL/GC,Course,Distance (NM),Total (NM),To go (NM),Speed (kn),ETA (UTC),Remarks\n');
  for (final (i, w) in r.waypoints.indexed) {
    final l = i == 0 ? null : legs[i - 1];
    b.writeln([
      i + 1, w.name.replaceAll(',', ' '), _dm(w.lat, true), _dm(w.lon, false), i == 0 ? '' : (w.leg == LegType.greatCircle ? 'GC' : 'RL'),
      l == null ? '' : l.course.toStringAsFixed(1), l == null ? '' : l.distance.toStringAsFixed(2), l == null ? '0' : l.total.toStringAsFixed(2),
      l == null ? legs.fold<double>(0, (s, x) => s + x.distance).toStringAsFixed(2) : l.toGo.toStringAsFixed(2),
      l == null ? '' : l.speed.toStringAsFixed(1), l?.eta == null ? '' : l!.eta!.toUtc().toIso8601String(), w.remarks.replaceAll(',', ' '),
    ].join(','));
  }
  return b.toString();
}

// ------------------------------------------------------------ GPX (OpenCPN and others)

String? _tag(String xml, String name) => RegExp('<$name[^>]*>(.*?)</$name>', dotAll: true).firstMatch(xml)?.group(1)?.trim();

/// GPX route: the first <rte> with its <rtept> points; if the file has no
/// route, its <wpt> waypoints in file order.
RoutePlan routeFromGpx(String xml) {
  final rte = RegExp(r'<rte\b[^>]*>(.*?)</rte>', dotAll: true).firstMatch(xml)?.group(1);
  final src = rte ?? xml;
  final pt = rte != null ? 'rtept' : 'wpt';
  final wps = <Waypoint>[];
  for (final m in RegExp('<$pt\\b([^>]*?)(?:/>|>(.*?)</$pt>)', dotAll: true).allMatches(src)) {
    final lat = double.tryParse(_attr(m.group(1)!, 'lat')), lon = double.tryParse(_attr(m.group(1)!, 'lon'));
    if (lat == null || lon == null) continue;
    final body = m.group(2) ?? '';
    wps.add(Waypoint(name: _unesc(_tag(body, 'name') ?? 'WP ${wps.length + 1}'), lat: lat, lon: lon, remarks: _unesc(_tag(body, 'desc') ?? '')));
  }
  if (wps.length < 2) throw const FormatException('No route found in this GPX file.');
  final name = rte == null ? null : _tag(rte.split('<rtept').first, 'name');
  final r = RoutePlan(name: _unesc(name ?? 'Imported route'), waypoints: wps);
  final sp = double.tryParse(_tag(src, 'opencpn:planned_speed') ?? '');
  if (sp != null && sp > 0) r.speed = sp;
  return r;
}

/// GPX 1.1 route, with the OpenCPN extensions for planned speed and departure,
/// so the plan opens in OpenCPN as a route ready to activate.
String routeToGpx(RoutePlan r, {String? from, String? to}) {
  final b = StringBuffer('<?xml version="1.0" encoding="UTF-8"?>\n')
    ..writeln('<gpx version="1.1" creator="PassPlan" xmlns="http://www.topografix.com/GPX/1/1" xmlns:opencpn="http://www.opencpn.org">')
    ..writeln('  <rte>')
    ..writeln('    <name>${_esc(r.name)}</name>')
    ..writeln('    <extensions>');
  if (from != null && from.isNotEmpty) b.writeln('      <opencpn:start>${_esc(from)}</opencpn:start>');
  if (to != null && to.isNotEmpty) b.writeln('      <opencpn:end>${_esc(to)}</opencpn:end>');
  b.writeln('      <opencpn:viz>1</opencpn:viz>');
  b.writeln('      <opencpn:planned_speed>${r.speed}</opencpn:planned_speed>');
  if (r.etd != null) b.writeln('      <opencpn:planned_departure>${r.etd!.toUtc().toIso8601String().split('.').first}Z</opencpn:planned_departure>');
  b.writeln('    </extensions>');
  for (final w in r.waypoints) {
    b
      ..writeln('    <rtept lat="${w.lat.toStringAsFixed(7)}" lon="${w.lon.toStringAsFixed(7)}">')
      ..writeln('      <name>${_esc(w.name)}</name>');
    if (w.remarks.isNotEmpty) b.writeln('      <desc>${_esc(w.remarks)}</desc>');
    b
      ..writeln('      <sym>diamond</sym>')
      ..writeln('      <type>WPT</type>')
      ..writeln('      <extensions><opencpn:viz>1</opencpn:viz><opencpn:viz_name>1</opencpn:viz_name></extensions>')
      ..writeln('    </rtept>');
  }
  b
    ..writeln('  </rte>')
    ..writeln('</gpx>');
  return b.toString();
}

// ------------------------------------------------------------ Transas / Navi-Sailor RT3

/// Transas (Wartsila) Navi-Sailor route, .rt3: XML with <WayPoint WPName=..
/// Lat=.. Lon=..>, positions in minutes of arc (south and west negative).
RoutePlan routeFromRt3(String xml) {
  final head = RegExp(r'<TSH_Route[^>]*>').firstMatch(xml)?.group(0) ?? '';
  final wps = <Waypoint>[];
  for (final m in RegExp(r'<WayPoint\b[^>]*>').allMatches(xml)) {
    final t = m.group(0)!;
    final lat = double.tryParse(_attr(t, 'Lat')), lon = double.tryParse(_attr(t, 'Lon'));
    if (lat == null || lon == null) continue;
    final n = _unesc(_attr(t, 'WPName'));
    wps.add(Waypoint(
      name: n.isEmpty ? 'WP ${wps.length + 1}' : n,
      lat: lat / 60,
      lon: lon / 60,
      leg: _attr(t, 'RouteLineType').toLowerCase().contains('great') ? LegType.greatCircle : LegType.rhumb,
      xtd: double.tryParse(_attr(t, 'PortXTE')),
      turnRadius: double.tryParse(_attr(t, 'TurnRadius')),
    ));
  }
  if (wps.length < 2) throw const FormatException('No waypoints found in this RT3 file.');
  final n = _unesc(_attr(head, 'RtName'));
  return RoutePlan(name: n.isEmpty ? 'Imported route' : n, waypoints: wps);
}

// ------------------------------------------------------------ any table (Furuno, JRC and other CSV / text exports)

/// Reads a waypoint table whatever its column order: finds the latitude and
/// longitude in each line by their N/S and E/W letters (in one cell or split
/// over degrees, minutes, letter cells), or by a header naming the columns.
RoutePlan routeFromTable(String text) {
  var name = 'Imported route';
  final lines = text.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
  int? latCol, lonCol, nameCol;
  final wps = <Waypoint>[];

  double? coord(List<String> c, int at, bool isLat, void Function(int used) took) {
    final letters = isLat ? RegExp(r'[NS]') : RegExp(r'[EW]');
    for (var n = 1; n <= 4 && at + n <= c.length; n++) {
      final joined = c.sublist(at, at + n).join(' ').toUpperCase();
      if (!letters.hasMatch(joined)) continue;
      if (RegExp(r'[A-Z]').allMatches(joined).length != 1) return null; // some other word
      final v = parseCoordinate(joined, isLat: isLat);
      if (v != null) {
        took(n);
        return v;
      }
    }
    return null;
  }

  for (final line in lines) {
    final c = _splitCsv(line);
    if (c.length >= 2 && c[0].toLowerCase().replaceAll(':', '').trim().startsWith('route name')) {
      if (c[1].isNotEmpty) name = c[1];
      continue;
    }
    final lower = [for (final x in c) x.toLowerCase()];
    final hasLat = lower.indexWhere((x) => x == 'lat' || x.startsWith('latitude') || x == 'lat.');
    final hasLon = lower.indexWhere((x) => x == 'lon' || x == 'long' || x.startsWith('longitude') || x == 'lon.' || x == 'lng');
    if (hasLat >= 0 && hasLon >= 0 && wps.isEmpty) {
      latCol = hasLat;
      lonCol = hasLon;
      final n = lower.indexWhere((x) => x.contains('name') || x == 'waypoint' || x == 'wpt' || x == 'wp');
      nameCol = n >= 0 ? n : null;
      continue;
    }
    double? lat, lon;
    var first = -1;
    // 1) hemisphere letters anywhere in the line
    for (var i = 0; i < c.length && lat == null; i++) {
      var used = 0;
      final v = coord(c, i, true, (n) => used = n);
      if (v == null) continue;
      for (var j = i + used; j < c.length; j++) {
        final w = coord(c, j, false, (_) {});
        if (w != null) {
          lat = v;
          lon = w;
          first = i;
          break;
        }
      }
    }
    // 2) plain decimal degrees under a header
    if (lat == null && latCol != null && lonCol != null && latCol < c.length && lonCol < c.length) {
      lat = parseCoordinate(c[latCol], isLat: true);
      lon = parseCoordinate(c[lonCol], isLat: false);
      first = latCol < lonCol ? latCol : lonCol;
    }
    if (lat == null || lon == null) continue;
    var nm = '';
    if (nameCol != null && nameCol < c.length) nm = c[nameCol];
    if (nm.isEmpty) {
      // the last cell before the position that is not just a running number
      for (var k = first - 1; k >= 0; k--) {
        if (c[k].isNotEmpty && double.tryParse(c[k]) == null) {
          nm = c[k];
          break;
        }
      }
    }
    final gc = c.any((x) => x.toUpperCase() == 'GC' || x.toLowerCase().contains('great'));
    wps.add(Waypoint(name: nm.isEmpty ? 'WP ${wps.length + 1}' : nm, lat: lat, lon: lon, leg: gc ? LegType.greatCircle : LegType.rhumb));
  }
  if (wps.length < 2) throw const FormatException('No waypoints found. The file needs a latitude and a longitude on each line.');
  return RoutePlan(name: name, waypoints: wps);
}

/// Reads a route file of any supported kind, told apart by its content:
/// RTZ (the ECDIS standard), Transas RT3, GPX, or a CSV / text table.
RoutePlan routeFromAny(String text) {
  final t = text.replaceFirst('﻿', '').trimLeft();
  if (t.startsWith('<')) {
    if (t.contains('<gpx')) return routeFromGpx(t);
    if (t.contains('TSH_Route') || t.contains('<WayPoint ')) return routeFromRt3(t);
    if (t.contains('<route')) return routeFromRtz(t);
    throw const FormatException('This XML file is not a route PassPlan knows (RTZ, RT3 or GPX).');
  }
  return routeFromTable(t);
}
