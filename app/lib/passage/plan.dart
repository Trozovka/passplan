import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// One line of the UKC sheet (a berth, anchorage or stretch of the route).
class UkcLeg {
  String label;
  double? depth, tide, speed, width, heel, density;
  double tideReduction, bottom, weather, obstruction;
  Catzoc catzoc;
  UkcLeg({this.label = '', this.depth, this.tide = 0, this.speed, this.width, this.heel = 0, this.density = 1.025, this.tideReduction = 0, this.bottom = 0, this.weather = 0, this.obstruction = 0, this.catzoc = Catzoc.notAssessed});

  Map<String, Object?> toJson() => {
        'label': label, 'depth': depth, 'tide': tide, 'speed': speed, 'width': width, 'heel': heel, 'density': density,
        'tideReduction': tideReduction, 'bottom': bottom, 'weather': weather, 'obstruction': obstruction, 'catzoc': catzoc.name,
      };
  factory UkcLeg.fromJson(Map<String, dynamic> j) {
    double? d(String k) => (j[k] as num?)?.toDouble();
    return UkcLeg(
      label: j['label'] as String? ?? '', depth: d('depth'), tide: d('tide') ?? 0, speed: d('speed'), width: d('width'), heel: d('heel') ?? 0,
      density: d('density') ?? 1.025, tideReduction: d('tideReduction') ?? 0, bottom: d('bottom') ?? 0, weather: d('weather') ?? 0,
      obstruction: d('obstruction') ?? 0, catzoc: Catzoc.values.asNameMap()[j['catzoc']] ?? Catzoc.notAssessed,
    );
  }
}

/// A chart or publication needed for the passage.
class ChartItem {
  String type, number, title, scale, correctedTo;
  ChartItem({this.type = 'Paper chart', this.number = '', this.title = '', this.scale = '', this.correctedTo = ''});
  Map<String, Object?> toJson() => {'type': type, 'number': number, 'title': title, 'scale': scale, 'correctedTo': correctedTo};
  factory ChartItem.fromJson(Map<String, dynamic> j) => ChartItem(
        type: j['type'] as String? ?? '', number: j['number'] as String? ?? '', title: j['title'] as String? ?? '',
        scale: j['scale'] as String? ?? '', correctedTo: j['correctedTo'] as String? ?? '');
}

/// A complete passage plan: the route plus the particulars a company form asks for.
class PassagePlan {
  String id;
  RoutePlan route;
  final Map<String, String> info; // vessel, voyage, from, to, drafts, prepared by ...
  double? beam, cb, fwaMm, draft; // ship data for the UKC sheet
  final List<UkcLeg> ukc;
  final List<ChartItem> charts;
  PassagePlan({String? id, required this.route, Map<String, String>? info, this.beam, this.cb, this.fwaMm, this.draft, List<UkcLeg>? ukc, List<ChartItem>? charts})
      : id = id ?? 'p${DateTime.now().microsecondsSinceEpoch}',
        info = info ?? {},
        ukc = ukc ?? [],
        charts = charts ?? [];

  static const infoFields = <(String, String)>[
    ('company', 'Company / form title'), ('vessel', 'Vessel'), ('voyage', 'Voyage number'), ('from', 'From port'), ('to', 'To port'),
    ('draftDep', 'Departure draft F / A'), ('draftArr', 'Arrival draft F / A'), ('zoneDep', 'Time zone at departure'), ('zoneArr', 'Time zone at arrival'),
    ('prepared', 'Prepared by'), ('approved', 'Approved by (Master)'), ('remarks', 'Remarks'),
  ];

  UkcResult? ukcResult(UkcLeg l) {
    if (l.depth == null || l.speed == null || beam == null || cb == null || draft == null) return null;
    return ukcForLeg(UkcInput(
      chartedDepth: l.depth!, tide: l.tide ?? 0, draft: draft!, beam: beam!, cb: cb!, fwaMm: fwaMm ?? 0, speed: l.speed!, heelDeg: l.heel ?? 0,
      density: l.density ?? 1.025, channelWidth: l.width, catzoc: l.catzoc, tideReduction: l.tideReduction, bottom: l.bottom, weather: l.weather, obstruction: l.obstruction,
    ));
  }

  Map<String, Object?> toJson() => {
        'navbookPlan': 1, 'id': id, 'route': route.toJson(), 'info': info, 'beam': beam, 'cb': cb, 'fwaMm': fwaMm, 'draft': draft,
        'ukc': [for (final u in ukc) u.toJson()], 'charts': [for (final c in charts) c.toJson()],
      };
  factory PassagePlan.fromJson(Map<String, dynamic> j) {
    double? d(String k) => (j[k] as num?)?.toDouble();
    return PassagePlan(
      id: j['id'] as String?,
      route: RoutePlan.fromJson(Map<String, dynamic>.from(j['route'] as Map)),
      info: Map<String, String>.from((j['info'] as Map?) ?? const {}),
      beam: d('beam'), cb: d('cb'), fwaMm: d('fwaMm'), draft: d('draft'),
      ukc: [for (final u in (j['ukc'] as List? ?? const [])) UkcLeg.fromJson(Map<String, dynamic>.from(u as Map))],
      charts: [for (final c in (j['charts'] as List? ?? const [])) ChartItem.fromJson(Map<String, dynamic>.from(c as Map))],
    );
  }
}

/// Chart list as exported by a chart supplier or planning station: one item
/// per line, tab separated: type, number, title, scale, status. Lines starting
/// with # and the header line are skipped.
List<ChartItem> chartsFromText(String text) {
  final out = <ChartItem>[];
  for (final line in text.split(RegExp(r'\r?\n'))) {
    if (line.trim().isEmpty || line.startsWith('#')) continue;
    final c = line.split('\t').map((x) => x.trim()).toList();
    if (c.length < 3 || c[0].toLowerCase() == 'product type') continue;
    out.add(ChartItem(type: c[0], number: c[1], title: c[2], scale: c.length > 3 ? c[3] : '', correctedTo: c.length > 4 ? c[4] : ''));
  }
  return out;
}

/// A saved place: pilot station, anchorage, port, reporting point.
class SavedWaypoint {
  final String name;
  final double lat, lon;
  const SavedWaypoint(this.name, this.lat, this.lon);
  Map<String, Object?> toJson() => {'name': name, 'lat': lat, 'lon': lon};
  factory SavedWaypoint.fromJson(Map<String, dynamic> j) => SavedWaypoint(j['name'] as String, (j['lat'] as num).toDouble(), (j['lon'] as num).toDouble());
}

/// Passage plans and the waypoint list, kept as files on this device.
/// One "PassPlan data file" carries everything to another computer or phone.
class PlanStore extends ChangeNotifier {
  final List<PassagePlan> plans = [];
  final List<SavedWaypoint> waypoints = [];
  Directory? _dir;

  Future<void> load({Directory? dir}) async {
    _dir = dir ?? Directory('${(await getApplicationSupportDirectory()).path}${Platform.pathSeparator}passage');
    await _dir!.create(recursive: true);
    plans.clear();
    waypoints.clear();
    for (final f in _dir!.listSync().whereType<File>()) {
      try {
        final j = jsonDecode(await f.readAsString());
        if (f.path.endsWith('waypoints.json')) {
          waypoints.addAll([for (final w in j as List) SavedWaypoint.fromJson(Map<String, dynamic>.from(w as Map))]);
        } else if (f.path.endsWith('.json') && j is Map && j['navbookPlan'] == 1) {
          plans.add(PassagePlan.fromJson(Map<String, dynamic>.from(j)));
        }
      } catch (_) {
        // a damaged file is skipped, never crashes the app
      }
    }
    plans.sort((a, b) => a.route.name.toLowerCase().compareTo(b.route.name.toLowerCase()));
    notifyListeners();
  }

  File? _file(PassagePlan p) => _dir == null ? null : File('${_dir!.path}${Platform.pathSeparator}${p.id}.json');

  Future<void> save(PassagePlan p) async {
    if (!plans.contains(p)) plans.add(p);
    final f = _file(p);
    if (f != null) {
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(p.toJson()), flush: true);
      await tmp.rename(f.path);
    }
    notifyListeners();
  }

  Future<void> delete(PassagePlan p) async {
    plans.remove(p);
    final f = _file(p);
    if (f != null && await f.exists()) await f.delete();
    notifyListeners();
  }

  Future<void> saveWaypoint(SavedWaypoint w) async {
    waypoints.removeWhere((x) => x.name.toLowerCase() == w.name.toLowerCase());
    waypoints.add(w);
    waypoints.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    await _writeWaypoints();
    notifyListeners();
  }

  Future<void> deleteWaypoint(SavedWaypoint w) async {
    waypoints.remove(w);
    await _writeWaypoints();
    notifyListeners();
  }

  Future<void> _writeWaypoints() async {
    if (_dir == null) return;
    await File('${_dir!.path}${Platform.pathSeparator}waypoints.json').writeAsString(jsonEncode([for (final w in waypoints) w.toJson()]));
  }

  /// Everything in one file, to move between the laptop and the phone.
  String exportAll() => jsonEncode({
        'navbookData': 1,
        'exported': DateTime.now().toUtc().toIso8601String(),
        'plans': [for (final p in plans) p.toJson()],
        'waypoints': [for (final w in waypoints) w.toJson()],
      });

  /// Merges a PassPlan data file: plans with the same id are replaced.
  Future<({int plans, int waypoints})> importAll(String text) async {
    final j = jsonDecode(text);
    if (j is! Map || j['navbookData'] != 1) throw const FormatException('This is not a PassPlan data file.');
    var np = 0, nw = 0;
    for (final x in (j['plans'] as List? ?? const [])) {
      final p = PassagePlan.fromJson(Map<String, dynamic>.from(x as Map));
      plans.removeWhere((q) => q.id == p.id);
      await save(p);
      np++;
    }
    for (final x in (j['waypoints'] as List? ?? const [])) {
      await saveWaypoint(SavedWaypoint.fromJson(Map<String, dynamic>.from(x as Map)));
      nw++;
    }
    return (plans: np, waypoints: nw);
  }
}

final planStore = PlanStore();
