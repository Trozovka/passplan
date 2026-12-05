import 'package:core/core.dart';
import 'package:excel/excel.dart';

import '../ui/nav_fields.dart';
import 'plan.dart';

/// The waypoint columns a company form may want; the officer picks which and
/// PassPlan remembers the choice.
const waypointColumns = <(String, String)>[
  ('no', 'WP No'), ('name', 'Waypoint'), ('lat', 'Latitude'), ('lon', 'Longitude'), ('leg', 'RL/GC'), ('course', 'Course (T)'),
  ('dist', 'Distance (NM)'), ('total', 'Total (NM)'), ('togo', 'DTG (NM)'), ('speed', 'Speed (kn)'), ('eta', 'ETA (UTC)'),
  ('xtd', 'XTD (NM)'), ('radius', 'Turn radius (NM)'), ('remarks', 'Remarks'),
];

/// Builds the passage plan workbook: Summary, Waypoints, UKC, Charts.
List<int> planToXlsx(PassagePlan p, {Set<String>? columns}) {
  final cols = columns == null || columns.isEmpty ? {for (final c in waypointColumns) c.$1} : columns;
  final x = Excel.createExcel();
  final first = x.getDefaultSheet()!;
  x.rename(first, 'Summary');
  final legs = p.route.legs();
  TextCellValue t(String s) => TextCellValue(s);
  DoubleCellValue n(double v, [int d = 2]) => DoubleCellValue(double.parse(v.toStringAsFixed(d)));

  final s = x['Summary'];
  s.appendRow([t(p.info['company']?.isNotEmpty == true ? p.info['company']! : 'PASSAGE PLAN')]);
  s.appendRow([t('Route'), t(p.route.name)]);
  for (final (k, label) in PassagePlan.infoFields.skip(1)) {
    if ((p.info[k] ?? '').isNotEmpty) s.appendRow([t(label), t(p.info[k]!)]);
  }
  s.appendRow([t('Planned speed (kn)'), n(p.route.speed, 1)]);
  s.appendRow([t('Total distance (NM)'), n(p.route.totalDistance, 1)]);
  s.appendRow([t('Steaming time'), t(fmtHours(p.route.totalHours))]);
  if (p.route.etd != null) s.appendRow([t('ETD (UTC)'), t(fmtUtc(p.route.etd!))]);
  if (legs.isNotEmpty && legs.last.eta != null) s.appendRow([t('ETA (UTC)'), t(fmtUtc(legs.last.eta!))]);
  s.appendRow([t('Prepared with PassPlan. A cross-check: verify against ECDIS and the charts.')]);

  final w = x['Waypoints'];
  w.appendRow([for (final c in waypointColumns) if (cols.contains(c.$1)) t(c.$2)]);
  for (final (i, wp) in p.route.waypoints.indexed) {
    final l = i == 0 ? null : legs[i - 1];
    final cells = <String, CellValue>{
      'no': IntCellValue(i + 1), 'name': t(wp.name), 'lat': t(fmtLat(wp.lat)), 'lon': t(fmtLon(wp.lon)),
      'leg': t(i == 0 ? '' : (wp.leg == LegType.greatCircle ? 'GC' : 'RL')),
      'course': l == null ? t('') : n(l.course, 1), 'dist': l == null ? t('') : n(l.distance),
      'total': n(l?.total ?? 0), 'togo': n(l?.toGo ?? p.route.totalDistance),
      'speed': l == null ? t('') : n(l.speed, 1), 'eta': t(i == 0 ? (p.route.etd == null ? '' : fmtUtc(p.route.etd!)) : (l!.eta == null ? '' : fmtUtc(l.eta!))),
      'xtd': wp.xtd == null ? t('') : n(wp.xtd!, 3), 'radius': wp.turnRadius == null ? t('') : n(wp.turnRadius!, 2), 'remarks': t(wp.remarks),
    };
    w.appendRow([for (final c in waypointColumns) if (cols.contains(c.$1)) cells[c.$1]!]);
  }

  if (p.ukc.isNotEmpty) {
    final u = x['UKC'];
    u.appendRow([t('Ship: beam ${p.beam ?? ''} m, Cb ${p.cb ?? ''}, FWA ${p.fwaMm ?? ''} mm, max draft ${p.draft ?? ''} m')]);
    u.appendRow([for (final h in ['Area / leg', 'Charted depth (m)', 'Tide (m)', 'Speed (kn)', 'Channel width (m)', 'CATZOC', 'Heel (deg)', 'Density', 'Heel increase (m)', 'Density sinkage (m)', 'Squat (m)', 'Dynamic draft (m)', 'Other allowances (m)', 'Dynamic UKC (m)', 'Required UKC (m)', 'ZOC allowance (m)', 'UKC to maintain (m)', 'Safety depth / contour (m)', 'Deep contour (m)', 'Result']) t(h)]);
    for (final l in p.ukc) {
      final r = p.ukcResult(l);
      u.appendRow([
        t(l.label), l.depth == null ? t('') : n(l.depth!), n(l.tide ?? 0), l.speed == null ? t('') : n(l.speed!, 1), l.width == null ? t('') : n(l.width!, 0),
        t(l.catzoc == Catzoc.notAssessed ? 'N/A' : l.catzoc.name.toUpperCase()), n(l.heel ?? 0, 1), n(l.density ?? 1.025, 3),
        if (r == null) ...[for (var i = 0; i < 12; i++) t('')] else ...[
          n(r.heel, 3), n(r.density, 3), n(r.squat, 3), n(r.dynamicDraft, 3), n(l.tideReduction + l.bottom + l.weather + l.obstruction), n(r.dynamicUkc, 3),
          n(r.required, 3), n(r.zoc, 3), n(r.toMaintain, 3), n(r.safetyDepth, 1), n(r.deepContour, 1), t(r.ok ? 'OK' : 'NOT ENOUGH'),
        ],
      ]);
    }
  }

  if (p.charts.isNotEmpty) {
    final c = x['Charts'];
    c.appendRow([for (final h in ['Type', 'Number', 'Title', 'Scale', 'Corrected to / status']) t(h)]);
    for (final i in p.charts) {
      c.appendRow([t(i.type), t(i.number), t(i.title), t(i.scale), t(i.correctedTo)]);
    }
  }
  return x.encode()!;
}
