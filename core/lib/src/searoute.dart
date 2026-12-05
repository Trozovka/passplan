/// Sea route finder: the Dart side of the open-source engine
/// github.com/Trozovka/seafarer-route (same data files, same method, checked
/// against that engine's reference figures).
///
/// Shortest route between two positions along a network of shipping lanes,
/// with open-sea legs straightened while they keep a margin from the coast.
/// Planning distances only, not for navigation: the network and the coast
/// file know nothing of depths, small islands, reefs, traffic separation
/// schemes, ice or weather.
library;

import 'dart:collection';
import 'dart:math' as m;
import 'dart:typed_data';

const double _nmPerRad = 6371.0088 / 1.852;
const double _rad = m.pi / 180;

class SeaPoint {
  final double lat, lon;
  const SeaPoint(this.lat, this.lon);
  @override
  bool operator ==(Object other) => other is SeaPoint && other.lat == lat && other.lon == lon;
  @override
  int get hashCode => Object.hash(lat, lon);
  @override
  String toString() => '($lat, $lon)';
}

/// Great-circle distance, nautical miles (haversine, mean sphere).
double seaDistanceNm(SeaPoint a, SeaPoint b) {
  final p1 = a.lat * _rad, p2 = b.lat * _rad, dp = p2 - p1, dl = (b.lon - a.lon) * _rad;
  final h = m.pow(m.sin(dp / 2), 2) + m.cos(p1) * m.cos(p2) * m.pow(m.sin(dl / 2), 2);
  return 2 * m.asin(m.min(1.0, m.sqrt(h))) * _nmPerRad;
}

double seaPathNm(List<SeaPoint> p) {
  var d = 0.0;
  for (var i = 1; i < p.length; i++) {
    d += seaDistanceNm(p[i - 1], p[i]);
  }
  return d;
}

/// The point a fraction [f] of the way along the great circle from [a] to [b].
SeaPoint seaAlong(SeaPoint a, SeaPoint b, double f) {
  final d = seaDistanceNm(a, b) / _nmPerRad;
  if (d < 1e-12) return a;
  final p1 = a.lat * _rad, l1 = a.lon * _rad, p2 = b.lat * _rad, l2 = b.lon * _rad;
  final x = m.sin((1 - f) * d) / m.sin(d), y = m.sin(f * d) / m.sin(d);
  final cx = x * m.cos(p1) * m.cos(l1) + y * m.cos(p2) * m.cos(l2);
  final cy = x * m.cos(p1) * m.sin(l1) + y * m.cos(p2) * m.sin(l2);
  final cz = x * m.sin(p1) + y * m.sin(p2);
  return SeaPoint(m.atan2(cz, m.sqrt(cx * cx + cy * cy)) / _rad, m.atan2(cy, cx) / _rad);
}

class SeaRouteError implements Exception {
  final String code, message;
  const SeaRouteError(this.code, this.message);
  @override
  String toString() => message;
}

class SeaRoute {
  final List<SeaPoint> points;
  final double distanceNm, startJoinNm, endJoinNm;
  final List<String> passes;
  const SeaRoute(this.points, this.distanceNm, this.startJoinNm, this.endJoinNm, this.passes);

  /// Fewer points: a point is dropped when leaving it out moves the track by
  /// less than [toleranceNm].
  List<SeaPoint> waypoints(double toleranceNm) => _simplify(points, m.max(0, toleranceNm).toDouble());

  /// Open-sea parts made straight where the leg keeps [marginNm] from every
  /// coast point. Small islands and reefs are not in the coast file.
  SeaRoute straightened(SeaCoast coast, double marginNm) {
    final p = points;
    if (p.length < 3) return this;
    final out = [p[0]];
    var i = 0;
    while (i < p.length - 1) {
      var j = i + 1;
      while (j + 1 < p.length && coast.clear(p[i], p[j + 1], marginNm)) {
        j++;
      }
      out.add(p[j]);
      i = j;
    }
    return SeaRoute(out, seaPathNm(out), startJoinNm, endJoinNm, passes);
  }
}

double _offTrackNm(SeaPoint p, SeaPoint a, SeaPoint b) {
  final d13 = seaDistanceNm(a, p) / _nmPerRad, leg = seaDistanceNm(a, b) / _nmPerRad;
  if (leg < 1e-12) return d13 * _nmPerRad;
  double brg(SeaPoint x, SeaPoint y) {
    final p1 = x.lat * _rad, p2 = y.lat * _rad, dl = (y.lon - x.lon) * _rad;
    return m.atan2(m.sin(dl) * m.cos(p2), m.cos(p1) * m.sin(p2) - m.sin(p1) * m.cos(p2) * m.cos(dl));
  }

  final dTheta = brg(a, p) - brg(a, b);
  final xt = m.asin((m.sin(d13) * m.sin(dTheta)).clamp(-1.0, 1.0));
  final c = m.cos(dTheta);
  final along = m.acos((m.cos(d13) / m.cos(xt)).clamp(-1.0, 1.0)) * (c > 0 ? 1 : (c < 0 ? -1 : 0));
  if (along < 0) return d13 * _nmPerRad;
  if (along > leg) return seaDistanceNm(p, b);
  return xt.abs() * _nmPerRad;
}

List<SeaPoint> _simplify(List<SeaPoint> pts, double tol) {
  if (pts.length < 3) return List.of(pts);
  final keep = List<bool>.filled(pts.length, false);
  keep[0] = true;
  keep[pts.length - 1] = true;
  final stack = <(int, int)>[(0, pts.length - 1)];
  while (stack.isNotEmpty) {
    final (i, j) = stack.removeLast();
    var worst = 0.0, at = 0;
    for (var k = i + 1; k < j; k++) {
      final d = _offTrackNm(pts[k], pts[i], pts[j]);
      if (d > worst) {
        worst = d;
        at = k;
      }
    }
    if (worst > tol && at > i) {
      keep[at] = true;
      stack.add((i, at));
      stack.add((at, j));
    }
  }
  return [for (var i = 0; i < pts.length; i++) if (keep[i]) pts[i]];
}

/// The network of shipping lanes (file format SRN1).
class SeaNetwork {
  final List<SeaPoint> _nodes = [];
  final List<List<int>> _to = []; // neighbours
  final List<List<double>> _nm = [];
  final List<List<int>> _pass = [];
  final List<String> _passes = [];
  late final List<int> _component;

  /// Canals, straits and passages that can be avoided.
  List<String> get passes => _passes.sublist(1);
  int get length => _nodes.length;

  SeaNetwork.fromBytes(Uint8List data) {
    final d = ByteData.sublistView(data);
    var at = 0;
    void need(int n) {
      if (at + n > data.length) throw const SeaRouteError('network', 'The lane network file ends early.');
    }

    need(5);
    if (String.fromCharCodes(data.sublist(0, 4)) != 'SRN1') throw const SeaRouteError('network', 'Not a lane network file.');
    at = 4;
    final np = data[at++];
    for (var i = 0; i < np; i++) {
      need(1);
      final n = data[at++];
      need(n);
      _passes.add(String.fromCharCodes(data.sublist(at, at + n)));
      at += n;
    }
    if (_passes.isEmpty || _passes.first.isNotEmpty) throw const SeaRouteError('network', 'The lane network file is damaged.');
    need(4);
    final lines = d.getUint32(at, Endian.little);
    at += 4;
    final index = HashMap<int, int>();
    for (var l = 0; l < lines; l++) {
      need(3);
      final pass = data[at];
      final n = d.getUint16(at + 1, Endian.little);
      at += 3;
      if (pass >= _passes.length) throw const SeaRouteError('network', 'The lane network file is damaged.');
      need(8 * n);
      int? prev;
      for (var k = 0; k < n; k++) {
        var lon = d.getInt32(at, Endian.little);
        final lat = d.getInt32(at + 4, Endian.little);
        at += 8;
        while (lon > 18000000) {
          lon -= 36000000;
        }
        if (lon == -18000000) lon = 18000000;
        if (lat.abs() > 9000000) throw const SeaRouteError('network', 'The lane network file is damaged.');
        final key = (lon + 18000000) * 20000000 + (lat + 9000000);
        var id = index[key];
        if (id == null) {
          id = _nodes.length;
          index[key] = id;
          _nodes.add(SeaPoint(lat / 1e5, lon / 1e5));
          _to.add([]);
          _nm.add([]);
          _pass.add([]);
        }
        if (prev != null && prev != id) {
          // lengths are kept as 32-bit floats, as in the Rust engine, so both give the same route
          final nm = Float32List.fromList([seaDistanceNm(_nodes[prev], _nodes[id])])[0];
          _to[prev].add(id);
          _nm[prev].add(nm);
          _pass[prev].add(pass);
          _to[id].add(prev);
          _nm[id].add(nm);
          _pass[id].add(pass);
        }
        prev = id;
      }
    }
    if (at != data.length || _nodes.isEmpty) throw const SeaRouteError('network', 'The lane network file is damaged.');
    _component = List<int>.filled(_nodes.length, -1);
    var next = 0;
    for (var s = 0; s < _nodes.length; s++) {
      if (_component[s] != -1) continue;
      final stack = [s];
      _component[s] = next;
      while (stack.isNotEmpty) {
        final n = stack.removeLast();
        for (final t in _to[n]) {
          if (_component[t] == -1) {
            _component[t] = next;
            stack.add(t);
          }
        }
      }
      next++;
    }
  }

  (int, double)? _nearest(SeaPoint p, int? component) {
    int? best;
    var bestD = double.infinity;
    for (var i = 0; i < _nodes.length; i++) {
      if (component != null && _component[i] != component) continue;
      final n = _nodes[i];
      if ((n.lat - p.lat).abs() * 60 > bestD) continue;
      final d = seaDistanceNm(p, n);
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best == null ? null : (best, bestD);
  }

  /// The shortest route along the lanes. [avoid]: pass names not to use. By
  /// default the two Arctic passages are avoided ([arctic] = true allows them).
  SeaRoute route(SeaPoint from, SeaPoint to, {List<String> avoid = const [], bool arctic = false, double maxSnapNm = 300}) {
    bool ok(SeaPoint p) => p.lat.isFinite && p.lon.isFinite && p.lat.abs() <= 90 && p.lon.abs() <= 360;
    if (!ok(from) || !ok(to)) throw const SeaRouteError('position', 'Not a valid latitude and longitude.');
    final banned = List<bool>.filled(_passes.length, false);
    for (final name in [...avoid, if (!arctic) ...['northwest', 'northeast']]) {
      final i = _passes.indexOf(name.toLowerCase());
      if (i <= 0) throw SeaRouteError('pass', 'Unknown pass "$name".');
      banned[i] = true;
    }
    final a = _nearest(from, null)!;
    if (a.$2 > maxSnapNm) throw SeaRouteError('far', 'No shipping lane near the start (nearest is ${a.$2.round()} nm away).');
    final b = _nearest(to, _component[a.$1]);
    if (b == null) throw const SeaRouteError('noroute', 'No sea route joins these two places.');
    if (b.$2 > maxSnapNm) throw SeaRouteError('far', 'No shipping lane near the end on the same waters (nearest is ${b.$2.round()} nm away).');

    final n = _nodes.length;
    final dist = List<double>.filled(n, double.infinity);
    final came = List<int>.filled(n, -1), camePass = List<int>.filled(n, 0);
    // binary heap of (cost, node); ties go to the lower node number, as in the Rust engine
    final heapC = <double>[], heapN = <int>[];
    bool less(int i, int j) => heapC[i] < heapC[j] || (heapC[i] == heapC[j] && heapN[i] < heapN[j]);
    void swap(int i, int j) {
      final c = heapC[i], k = heapN[i];
      heapC[i] = heapC[j];
      heapN[i] = heapN[j];
      heapC[j] = c;
      heapN[j] = k;
    }

    void push(double c, int node) {
      heapC.add(c);
      heapN.add(node);
      var i = heapC.length - 1;
      while (i > 0) {
        final p = (i - 1) >> 1;
        if (!less(i, p)) break;
        swap(i, p);
        i = p;
      }
    }

    (double, int) pop() {
      final top = (heapC[0], heapN[0]);
      final lc = heapC.removeLast(), ln = heapN.removeLast();
      if (heapC.isNotEmpty) {
        heapC[0] = lc;
        heapN[0] = ln;
        var i = 0;
        while (true) {
          final l = 2 * i + 1, r = l + 1;
          var s = i;
          if (l < heapC.length && less(l, s)) s = l;
          if (r < heapC.length && less(r, s)) s = r;
          if (s == i) break;
          swap(i, s);
          i = s;
        }
      }
      return top;
    }

    dist[a.$1] = 0;
    push(0, a.$1);
    while (heapC.isNotEmpty) {
      final (cost, node) = pop();
      if (node == b.$1) break;
      if (cost > dist[node]) continue;
      final to2 = _to[node], nm = _nm[node], ps = _pass[node];
      for (var k = 0; k < to2.length; k++) {
        if (banned[ps[k]]) continue;
        final c = cost + nm[k];
        if (c < dist[to2[k]]) {
          dist[to2[k]] = c;
          came[to2[k]] = node;
          camePass[to2[k]] = ps[k];
          push(c, to2[k]);
        }
      }
    }
    if (!dist[b.$1].isFinite) throw const SeaRouteError('noroute', 'No sea route joins these two places with the passes allowed.');
    final chain = [b.$1];
    final used = <int>[];
    var at = b.$1;
    while (at != a.$1) {
      final ps = camePass[at];
      if (ps != 0 && (used.isEmpty || used.last != ps)) used.add(ps);
      at = came[at];
      chain.add(at);
    }
    final pts = <SeaPoint>[from, for (final i in chain.reversed) _nodes[i], to];
    final clean = <SeaPoint>[];
    for (final p in pts) {
      if (clean.isEmpty || clean.last != p) clean.add(p);
    }
    return SeaRoute(clean, seaPathNm(clean), a.$2, b.$2, [for (final p in used.reversed) _passes[p]]);
  }
}

/// Coast points (file format SCP1): a point at least every 3 nm along the
/// coastlines of a 1:50m map, in 1-degree cells.
class SeaCoast {
  final Map<int, Uint8List> _cells = HashMap();
  static int _key(int lat, int lon) => (lat + 90) * 360 + (lon + 180);

  SeaCoast.fromBytes(Uint8List data) {
    if (data.length < 8 || String.fromCharCodes(data.sublist(0, 4)) != 'SCP1') throw const SeaRouteError('coast', 'Not a coast file.');
    final d = ByteData.sublistView(data);
    final n = d.getUint32(4, Endian.little);
    var at = 8;
    for (var i = 0; i < n; i++) {
      if (at + 6 > data.length) throw const SeaRouteError('coast', 'The coast file ends early.');
      final lat = d.getInt16(at, Endian.little), lon = d.getInt16(at + 2, Endian.little), count = d.getUint16(at + 4, Endian.little);
      at += 6;
      if (at + 2 * count > data.length) throw const SeaRouteError('coast', 'The coast file ends early.');
      _cells[_key(lat, lon)] = Uint8List.sublistView(data, at, at + 2 * count);
      at += 2 * count;
    }
    if (at != data.length) throw const SeaRouteError('coast', 'The coast file is damaged.');
  }

  /// Distance to the nearest coast point, if one lies within [withinNm].
  double? nearestNm(SeaPoint p, double withinNm) {
    final dlat = withinNm / 60;
    final dlon = dlat / m.max(0.05, m.cos(p.lat * _rad).abs());
    double? best;
    final lat0 = (p.lat - dlat).floor(), lat1 = (p.lat + dlat).floor();
    var lon0 = (p.lon - dlon).floor(), lon1 = (p.lon + dlon).floor();
    if (lon1 - lon0 >= 360) {
      lon0 = -180;
      lon1 = 179;
    }
    for (var cy = lat0; cy <= lat1; cy++) {
      if (cy < -90 || cy > 89) continue;
      for (var cx = lon0; cx <= lon1; cx++) {
        final wx = ((cx + 180) % 360 + 360) % 360 - 180;
        final pts = _cells[_key(cy, wx)];
        if (pts == null) continue;
        for (var k = 0; k < pts.length; k += 2) {
          final d = seaDistanceNm(p, SeaPoint(cy + (pts[k + 1] + 0.5) / 256, wx + (pts[k] + 0.5) / 256));
          if (d <= withinNm && (best == null || d < best)) best = d;
        }
      }
    }
    return best;
  }

  /// true when the great-circle leg keeps at least [marginNm] from every coast point.
  bool clear(SeaPoint a, SeaPoint b, double marginNm) {
    final d = seaDistanceNm(a, b);
    final step = (marginNm / 2).clamp(0.5, 3.0);
    final n = m.max(1, (d / step).ceil());
    final reach = m.sqrt(marginNm * marginNm + (step / 2) * (step / 2));
    for (var k = 0; k <= n; k++) {
      if (nearestNm(seaAlong(a, b, k / n), reach) != null) return false;
    }
    return true;
  }
}

class SeaPort {
  final String name, alternate, country, locode;
  final SeaPoint position;
  const SeaPort(this.name, this.alternate, this.country, this.locode, this.position);
  String get label => country.isEmpty ? name : '$name, $country';
}

/// The NGA World Port Index port list (tab-separated: name, alternate,
/// country, locode, latitude, longitude).
class SeaPorts {
  final List<SeaPort> ports = [];
  SeaPorts.fromTsv(String text) {
    for (final l in text.split('\n')) {
      final f = l.split('\t');
      if (f.length < 6) continue;
      final lat = double.tryParse(f[4]), lon = double.tryParse(f[5].trim());
      if (lat == null || lon == null) continue;
      var name = f[0], alt = f[1];
      final code = f[3];
      // The name seafarers use in English, with the list's own name kept as another name.
      final english = seaPortEnglishNames[code];
      if (english != null && !name.toLowerCase().contains(english.toLowerCase())) {
        alt = alt.isEmpty ? name : '$name; $alt';
        name = english;
      }
      final more = seaPortOtherNames[code];
      if (more != null) alt = alt.isEmpty ? more : '$alt; $more';
      ports.add(SeaPort(name, alt, f[2], code, SeaPoint(lat, lon)));
    }
  }

  /// Best matches first: exact UN/LOCODE, names starting with the text, then
  /// names, other names or countries containing every word typed. Accents are
  /// ignored. When nothing matches, names one or two letters away are offered
  /// (a typing slip such as "Pireaus").
  List<SeaPort> find(String query) {
    final q = seaFold(query.trim());
    final words = q.split(RegExp(r'[\s,]+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return [];
    final code = q.replaceAll(' ', '');
    final hits = <(int, SeaPort)>[];
    for (final p in ports) {
      final name = seaFold(p.name), alt = seaFold(p.alternate), country = seaFold(p.country);
      if (p.locode.isNotEmpty && p.locode.toLowerCase() == code) {
        hits.add((0, p));
        continue;
      }
      final all = '$name $alt $country';
      if (!words.every(all.contains)) continue;
      final altStarts = alt.split('; ').any((a) => a.startsWith(words[0]));
      hits.add((name == q ? 1 : name.startsWith(words[0]) ? 2 : altStarts ? 3 : 4, p));
    }
    if (hits.isEmpty && words[0].length >= 5) {
      final w = words[0], limit = w.length >= 7 ? 2 : 1;
      final rest = words.skip(1).toList();
      for (final p in ports) {
        if (rest.isNotEmpty && !rest.every(seaFold('${p.name} ${p.alternate} ${p.country}').contains)) continue;
        var best = 99;
        for (final n in [p.name, ...p.alternate.split('; ')]) {
          final f = seaFold(n);
          if (f.length < w.length - limit) continue;
          final d = _editDistance(w, f.length > w.length ? f.substring(0, w.length) : f, limit);
          if (d < best) best = d;
        }
        if (best <= limit) hits.add((10 + best, p));
      }
    }
    hits.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.name.compareTo(b.$2.name));
    return [for (final h in hits) h.$2];
  }
}

/// Lower case, accents taken off, so "Göteborg" finds "Goteborg".
String seaFold(String s) {
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    b.write(_plain[c] ?? c);
  }
  return b.toString();
}

const _plain = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'æ': 'ae', 'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ı': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ß': 'ss', 'ş': 's', 'ğ': 'g', 'ł': 'l', 'ń': 'n', 'ś': 's', 'ż': 'z',
  "'": '', '’': '', '.': '', '-': ' ',
};

int _editDistance(String a, String b, int limit) {
  if ((a.length - b.length).abs() > limit) return limit + 1;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  var prev2 = const <int>[];
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      cur[j] = m.min(m.min(prev[j] + 1, cur[j - 1] + 1), prev[j - 1] + cost);
      if (i > 1 && j > 1 && a.codeUnitAt(i - 1) == b.codeUnitAt(j - 2) && a.codeUnitAt(i - 2) == b.codeUnitAt(j - 1)) {
        cur[j] = m.min(cur[j], prev2[j - 2] + 1);
      }
    }
    prev2 = prev;
    prev = cur;
  }
  return prev[b.length];
}

/// Ports whose usual English name is not the name in the World Port Index.
/// The Index name stays findable as another name. Keyed by UN/LOCODE.
const seaPortEnglishNames = <String, String>{
  'GRPIR': 'Piraeus',
  'BEANR': 'Antwerp',
  'ITGOA': 'Genoa',
  'ITNAP': 'Naples',
  'PTLIS': 'Lisbon',
  'DKCPH': 'Copenhagen',
  'SEGOT': 'Gothenburg',
  'CUHAV': 'Havana',
  'VNSGN': 'Ho Chi Minh City',
  'ITVCE': 'Venice',
  'KRINC': 'Incheon',
  'AEDXB': 'Dubai',
  'AEJEA': 'Jebel Ali',
  'RULED': 'St Petersburg',
};

/// More names a seafarer may type for a port, added to its other names.
const seaPortOtherNames = <String, String>{
  'GRPIR': 'Pireas; Peiraias',
  'UAODS': 'Odessa',
  'INCCU': 'Kolkata',
  'BDCGP': 'Chattogram',
  'MMRGN': 'Yangon',
  'FRMRS': 'Marseilles',
  'FRDKK': 'Dunkirk',
  'GRSKG': 'Salonica; Salonika',
  'INBOM': 'Bombay',
  'CNSHK': 'Shenzhen',
  'CNYTN': 'Shenzhen',
  'CNCWN': 'Shenzhen',
  'RULED': 'Saint Petersburg',
  'CNTXG': 'Xingang',
};
