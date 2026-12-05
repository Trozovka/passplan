import 'dart:convert';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../store.dart';
import '../tools/p2p.dart';
import '../ui/components/components.dart';
import '../ui/nav_fields.dart';
import '../ui/theme/lb_theme.dart';
import '../ui/theme/tokens.dart';
import '../ui/theme_menu.dart';
import '../widgets.dart';
import 'export_xlsx.dart';
import 'files.dart';
import 'map_view.dart';
import 'plan.dart';

void _say(BuildContext context, String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

/// A short message with an Undo button, for a delete done by one click.
void _undoSay(BuildContext context, String msg, VoidCallback undo) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 8), action: SnackBarAction(label: 'Undo', onPressed: undo)));


// ------------------------------------------------------------ list of plans

class PlansScreen extends StatelessWidget {
  final AppStore? store;
  final PlanStore plans;
  const PlansScreen({super.key, this.store, required this.plans});

  Future<void> _import(BuildContext context) async {
    try {
      final text = await pickText('Route files', ['rtz', 'rt3', 'gpx', 'csv', 'txt', 'tsv', 'json', 'passplan', 'navbook']);
      if (text == null) return;
      final t = text.trimLeft();
      if (t.startsWith('{')) {
        final r = await plans.importAll(text);
        if (context.mounted) _say(context, 'Imported ${r.plans} plans and ${r.waypoints} saved waypoints.');
        return;
      }
      final route = routeFromAny(text);
      final p = PassagePlan(route: route);
      await plans.save(p);
      if (context.mounted) {
        _say(context, 'Imported ${route.waypoints.length} waypoints.');
        Navigator.push(context, MaterialPageRoute(builder: (_) => PlanEditor(plan: p, plans: plans, store: store)));
      }
    } on FormatException catch (e) {
      if (context.mounted) _say(context, e.message);
    } catch (_) {
      if (context.mounted) _say(context, 'Could not read that file.');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: plans,
        builder: (context, _) {
          final tt = Theme.of(context).textTheme;
          return Scaffold(
            appBar: AppBar(title: const Text('Passage plans'), actions: [if (store != null) ThemeMenuButton(store: store!), const SizedBox(width: Lb.s1)]),
            body: LbPage(maxWidth: 1000, children: [
              Wrap(spacing: Lb.s2, runSpacing: Lb.s1, children: [
                FilledButton.icon(
                  onPressed: () async {
                    final p = PassagePlan(route: RoutePlan(name: 'New passage'));
                    await plans.save(p);
                    if (context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => PlanEditor(plan: p, plans: plans, store: store)));
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('New plan'),
                ),
                OutlinedButton.icon(onPressed: () => _import(context), icon: const Icon(Icons.file_open_outlined), label: const Text('Import from ECDIS (RTZ, RT3, CSV, GPX)')),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => P2pTool(store: store, plans: plans))),
                  icon: const Icon(Icons.alt_route),
                  label: const Text('Draft a route between two ports'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final where = await saveFile('passplan-data.passplan', utf8.encode(plans.exportAll()));
                    if (where != null && context.mounted) _say(context, 'Saved: $where');
                  },
                  icon: const Icon(Icons.sync_alt),
                  label: const Text('Export all (for the phone or another PC)'),
                ),
              ]),
              const SizedBox(height: Lb.s3),
              if (plans.plans.isEmpty)
                const SectionCard(children: [
                  StatusChip(LbStatus.note('No plans yet. Start a new plan, or plot the route on the ECDIS, export it to a USB stick, and import that file here. PassPlan reads RTZ (every modern ECDIS), Transas RT3, GPX, and CSV or text waypoint lists from Furuno, JRC and others.')),
                ])
              else
                for (final p in plans.plans) ...[
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: const Icon(Icons.route_outlined, size: 32),
                      title: Text(p.route.name, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                      subtitle: Text(p.route.waypoints.length < 2
                          ? '${p.route.waypoints.length} waypoints'
                          : '${p.route.waypoints.length} waypoints, ${lbThousands(p.route.totalDistance, 1)} nm, ${fmtHours(p.route.totalHours)} at ${p.route.speed.toStringAsFixed(1)} kn'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlanEditor(plan: p, plans: plans, store: store))),
                    ),
                  ),
                  const SizedBox(height: Lb.s1),
                ],
            ]),
          );
        },
      );
}

// ------------------------------------------------------------ editor

class PlanEditor extends StatefulWidget {
  final PassagePlan plan;
  final PlanStore plans;
  final AppStore? store;
  const PlanEditor({super.key, required this.plan, required this.plans, this.store});
  @override
  State<PlanEditor> createState() => PlanEditorState();
}

class PlanEditorState extends State<PlanEditor> with SingleTickerProviderStateMixin {
  late final TabController tabs = TabController(length: 5, vsync: this);
  final mapKey = GlobalKey<RouteMapState>();
  bool addOnMap = false;
  int? selected;

  PassagePlan get p => widget.plan;
  RoutePlan get r => p.route;

  void changed([VoidCallback? f]) {
    setState(f ?? () {});
    widget.plans.save(p);
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  // ---------- dialogs

  Future<double?> _askNumber(String title, String label, String unit, {double? initial, bool negative = false}) async {
    final c = TextEditingController(text: initial == null ? '' : '$initial');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(width: 360, child: NumberField(label: label, unit: unit, controller: c, allowNegative: negative)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('OK')),
        ],
      ),
    );
    return ok == true ? lbParse(c.text) : null;
  }

  Future<void> editWaypoint(int? index, {double? lat, double? lon, int? insertAt}) async {
    final old = index == null ? null : r.waypoints[index];
    final la = LatLonInput(true)..value = old?.lat ?? lat, lo = LatLonInput(false)..value = old?.lon ?? lon;
    final name = TextEditingController(text: old?.name ?? 'WP ${r.waypoints.length + 1}');
    final speed = TextEditingController(text: old?.speed?.toString() ?? '');
    final xtd = TextEditingController(text: old?.xtd?.toString() ?? '');
    final radius = TextEditingController(text: old?.turnRadius?.toString() ?? '');
    final remarks = TextEditingController(text: old?.remarks ?? '');
    var leg = old?.leg ?? LegType.rhumb;
    var remember = false;
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(old == null ? 'Add waypoint' : 'Waypoint ${index! + 1}'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
                if (widget.plans.waypoints.isNotEmpty && old == null) ...[
                  const SizedBox(height: Lb.s1),
                  DropdownButtonFormField<SavedWaypoint>(
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'or take a saved waypoint'),
                    items: [for (final w in widget.plans.waypoints) DropdownMenuItem(value: w, child: Text(w.name))],
                    onChanged: (w) {
                      if (w == null) return;
                      name.text = w.name;
                      la.value = w.lat;
                      lo.value = w.lon;
                    },
                  ),
                ],
                const SizedBox(height: Lb.s2),
                LatLonField('Latitude', la),
                const SizedBox(height: Lb.s2),
                LatLonField('Longitude', lo),
                const SizedBox(height: Lb.s2),
                Text('Leg arriving at this waypoint', style: Theme.of(ctx).textTheme.labelMedium),
                const SizedBox(height: 6),
                SegmentedButton<LegType>(
                  showSelectedIcon: false,
                  segments: const [ButtonSegment(value: LegType.rhumb, label: Text('Rhumb line')), ButtonSegment(value: LegType.greatCircle, label: Text('Great circle'))],
                  selected: {leg},
                  onSelectionChanged: (v) => setLocal(() => leg = v.first),
                ),
                const SizedBox(height: Lb.s2),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: NumberField(label: 'Speed on this leg', unit: 'kn', controller: speed, required: false)),
                  const SizedBox(width: Lb.s1),
                  Expanded(child: NumberField(label: 'XTD', unit: 'nm', controller: xtd, required: false)),
                  const SizedBox(width: Lb.s1),
                  Expanded(child: NumberField(label: 'Turn radius', unit: 'nm', controller: radius, required: false)),
                ]),
                const SizedBox(height: Lb.s2),
                TextField(controller: remarks, decoration: const InputDecoration(labelText: 'Remarks (reporting point, position fixing, hazards)'), maxLines: 2),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: remember,
                  onChanged: (v) => setLocal(() => remember = v ?? false),
                  title: const Text('Keep in my saved waypoints'),
                ),
              ]),
            ),
          ),
          actions: [
            if (old != null) TextButton(onPressed: () => Navigator.pop(ctx, 'delete'), child: const Text('Delete')),
            if (old != null && index! > 0 && old.leg == LegType.greatCircle) TextButton(onPressed: () => Navigator.pop(ctx, 'expand'), child: const Text('Split GC into rhumb legs')),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'save'), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (action == null) return;
    if (action == 'delete') {
      final gone = r.waypoints[index!];
      changed(() => r.waypoints.removeAt(index));
      if (mounted) _undoSay(context, 'Waypoint "${gone.name}" deleted.', () => changed(() => r.waypoints.insert(index.clamp(0, r.waypoints.length), gone)));
      return;
    }
    if (la.value == null || lo.value == null) {
      if (mounted) _say(context, 'Latitude and longitude are needed.');
      return;
    }
    final w = Waypoint(name: name.text.trim().isEmpty ? 'WP' : name.text.trim(), lat: la.value!, lon: lo.value!, leg: leg, speed: lbParse(speed.text), xtd: lbParse(xtd.text), turnRadius: lbParse(radius.text), remarks: remarks.text.trim());
    changed(() {
      if (old != null) {
        r.waypoints[index!] = w;
      } else {
        r.waypoints.insert(insertAt ?? r.waypoints.length, w);
      }
    });
    if (remember) await widget.plans.saveWaypoint(SavedWaypoint(w.name, w.lat, w.lon));
    if (action == 'expand') {
      final every = await _askNumber('Split the great circle', 'A waypoint every', 'nm', initial: 300);
      if (every != null && every > 0) changed(() => r.expandGreatCircle(index!, everyNm: every));
    }
  }

  // ---------- tabs

  Widget _waypointsTab() {
    final lb = context.lb;
    final tt = Theme.of(context).textTheme;
    final legs = r.legs();
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    return ListView(padding: const EdgeInsets.all(Lb.s2), children: [
      GuideCard(
        pageKey: 'plan',
        prefs: widget.store?.prefs,
        setPref: widget.store?.setPref,
        steps: const [
          ['Waypoints: ', Icons.add, 'Add waypoint types a position. Tap a waypoint to change or delete it; Undo brings a deleted one back. A route exported from the ECDIS is brought in from the list of plans (Import).'],
          ['Map shows the route. UKC and Charts hold the depths and the charts for each leg.'],
          ['Summary and export: set the speed and departure time, then save to Excel, RTZ or GPX, or send the route to OpenCPN.'],
        ],
        note: 'The plan is saved by itself.',
      ),
      const SizedBox(height: Lb.s2),
      Wrap(spacing: Lb.s2, runSpacing: Lb.s1, crossAxisAlignment: WrapCrossAlignment.center, children: [
        FilledButton.icon(onPressed: () => editWaypoint(null), icon: const Icon(Icons.add), label: const Text('Add waypoint')),
        OutlinedButton.icon(
          onPressed: r.waypoints.length < 2 ? null : () => changed(() => r.waypoints.setAll(0, r.waypoints.reversed.toList())),
          icon: const Icon(Icons.swap_vert),
          label: const Text('Reverse route'),
        ),
        if (r.waypoints.length >= 2)
          Text('${lbThousands(r.totalDistance, 1)} nm   ${fmtHours(r.totalHours)}', style: lbNum(tt.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
      ]),
      const SizedBox(height: Lb.s2),
      if (r.waypoints.isEmpty)
        const SectionCard(children: [StatusChip(LbStatus.note('Add waypoints here, tap them on the Map tab, or import a route file from the plans list.'))]),
      if (wide && r.waypoints.isNotEmpty)
        Card(
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              showCheckboxColumn: false,
              headingTextStyle: tt.labelMedium?.copyWith(color: lb.c.textSecondary),
              dataTextStyle: lbNum(tt.bodyMedium),
              columns: const [
                DataColumn(label: Text('No')), DataColumn(label: Text('Waypoint')), DataColumn(label: Text('Latitude')), DataColumn(label: Text('Longitude')),
                DataColumn(label: Text('Leg')), DataColumn(label: Text('Course'), numeric: true), DataColumn(label: Text('Dist nm'), numeric: true),
                DataColumn(label: Text('Total'), numeric: true), DataColumn(label: Text('To go'), numeric: true), DataColumn(label: Text('kn'), numeric: true), DataColumn(label: Text('ETA (UTC)')),
              ],
              rows: [
                for (final (i, w) in r.waypoints.indexed)
                  DataRow(
                    onSelectChanged: (_) => editWaypoint(i),
                    cells: [
                      DataCell(Text('${i + 1}')), DataCell(Text(w.name)), DataCell(Text(fmtLat(w.lat))), DataCell(Text(fmtLon(w.lon))),
                      DataCell(Text(i == 0 ? '' : (w.leg == LegType.greatCircle ? 'GC' : 'RL'))),
                      DataCell(Text(i == 0 ? '' : fmtBearing(legs[i - 1].course))),
                      DataCell(Text(i == 0 ? '' : legs[i - 1].distance.toStringAsFixed(2))),
                      DataCell(Text(i == 0 ? '0.0' : lbThousands(legs[i - 1].total, 1))),
                      DataCell(Text(lbThousands(i == 0 ? r.totalDistance : legs[i - 1].toGo, 1))),
                      DataCell(Text(i == 0 ? '' : legs[i - 1].speed.toStringAsFixed(1))),
                      DataCell(Text(i == 0 ? (r.etd == null ? '' : fmtUtc(r.etd!).substring(5, 16)) : (legs[i - 1].eta == null ? '' : fmtUtc(legs[i - 1].eta!).substring(5, 16)))),
                    ],
                  ),
              ],
            ),
          ),
        ),
      if (!wide)
        for (final (i, w) in r.waypoints.indexed) ...[
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: CircleAvatar(radius: 16, backgroundColor: lb.c.fill, foregroundColor: lb.c.onFill, child: Text('${i + 1}', style: tt.labelMedium?.copyWith(color: lb.c.onFill))),
              title: Text(w.name, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              subtitle: Text('${fmtLat(w.lat)}  ${fmtLon(w.lon)}'
                  '${i == 0 ? '' : '\n${w.leg == LegType.greatCircle ? 'GC' : 'RL'} ${fmtBearing(legs[i - 1].course)}  ${legs[i - 1].distance.toStringAsFixed(1)} nm  to go ${lbThousands(legs[i - 1].toGo, 1)}'}'),
              isThreeLine: i > 0,
              onTap: () => editWaypoint(i),
            ),
          ),
          const SizedBox(height: Lb.s1),
        ],
    ]);
  }

  Widget _mapTab() => Column(children: [
        Padding(
          padding: const EdgeInsets.all(Lb.s1),
          child: Row(children: [
            Expanded(child: Text(addOnMap ? 'Tap the map to add a waypoint.' : 'Turn on "Add by tapping" to plot waypoints on the map.', style: Theme.of(context).textTheme.bodySmall)),
            const SizedBox(width: Lb.s1),
            FilterChip(label: const Text('Add by tapping'), selected: addOnMap, onSelected: (v) => setState(() => addOnMap = v)),
          ]),
        ),
        Expanded(
          child: RouteMap(
            key: mapKey,
            waypoints: r.waypoints,
            selected: selected,
            onTap: addOnMap ? (lat, lon) => editWaypoint(null, lat: lat, lon: lon) : null,
          ),
        ),
      ]);

  Future<void> _editUkc(int? index) async {
    final l = index == null ? UkcLeg(label: 'Leg ${p.ukc.length + 1}', density: 1.025) : p.ukc[index];
    final label = TextEditingController(text: l.label);
    TextEditingController n(double? v) => TextEditingController(text: v == null ? '' : '$v');
    final depth = n(l.depth), tide = n(l.tide), speed = n(l.speed), width = n(l.width), heel = n(l.heel), density = n(l.density);
    final tr = n(l.tideReduction), bottom = n(l.bottom), weather = n(l.weather), obst = n(l.obstruction);
    var zoc = l.catzoc;
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(index == null ? 'Add UKC line' : 'UKC line'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextField(controller: label, decoration: const InputDecoration(labelText: 'Berth, anchorage or legs (e.g. WP4-WP23)')),
                const SizedBox(height: Lb.s2),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: NumberField(label: 'Least charted depth', unit: 'm', controller: depth)),
                  const SizedBox(width: Lb.s1),
                  Expanded(child: NumberField(label: 'Height of tide', unit: 'm', controller: tide, allowNegative: true, required: false)),
                ]),
                const SizedBox(height: Lb.s2),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: NumberField(label: 'Maximum speed', unit: 'kn', controller: speed)),
                  const SizedBox(width: Lb.s1),
                  Expanded(child: NumberField(label: 'Channel width (confined)', unit: 'm', controller: width, required: false)),
                ]),
                const SizedBox(height: Lb.s2),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: NumberField(label: 'Expected heel', unit: '°', controller: heel, required: false)),
                  const SizedBox(width: Lb.s1),
                  Expanded(child: NumberField(label: 'Water density', unit: 't/m3', controller: density, required: false)),
                ]),
                const SizedBox(height: Lb.s2),
                DropdownButtonFormField<Catzoc>(
                  initialValue: zoc,
                  decoration: const InputDecoration(labelText: 'CATZOC of the chart'),
                  items: [for (final z in Catzoc.values) DropdownMenuItem(value: z, child: Text(z == Catzoc.notAssessed ? 'Not applicable' : z.name.toUpperCase()))],
                  onChanged: (v) => setLocal(() => zoc = v ?? zoc),
                ),
                const SizedBox(height: Lb.s2),
                Text('Allowances (m)', style: Theme.of(ctx).textTheme.labelMedium),
                const SizedBox(height: 6),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: NumberField(label: 'Tide cut (wind, pressure)', unit: 'm', controller: tr, required: false)),
                  const SizedBox(width: Lb.s1),
                  Expanded(child: NumberField(label: 'Bottom (sand waves, silt)', unit: 'm', controller: bottom, required: false)),
                ]),
                const SizedBox(height: Lb.s2),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: NumberField(label: 'Weather / sea', unit: 'm', controller: weather, required: false)),
                  const SizedBox(width: Lb.s1),
                  Expanded(child: NumberField(label: 'Pipelines, obstructions', unit: 'm', controller: obst, required: false)),
                ]),
              ]),
            ),
          ),
          actions: [
            if (index != null) TextButton(onPressed: () => Navigator.pop(ctx, 'delete'), child: const Text('Delete')),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'save'), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (action == null) return;
    if (action == 'delete') {
      final gone = p.ukc[index!];
      changed(() => p.ukc.removeAt(index));
      if (mounted) _undoSay(context, 'UKC line deleted.', () => changed(() => p.ukc.insert(index.clamp(0, p.ukc.length), gone)));
      return;
    }
    l
      ..label = label.text.trim()
      ..depth = lbParse(depth.text)
      ..tide = lbParse(tide.text) ?? 0
      ..speed = lbParse(speed.text)
      ..width = lbParse(width.text)
      ..heel = lbParse(heel.text) ?? 0
      ..density = lbParse(density.text) ?? 1.025
      ..tideReduction = lbParse(tr.text) ?? 0
      ..bottom = lbParse(bottom.text) ?? 0
      ..weather = lbParse(weather.text) ?? 0
      ..obstruction = lbParse(obst.text) ?? 0
      ..catzoc = zoc;
    changed(() {
      if (index == null) p.ukc.add(l);
    });
  }

  Widget _shipField(String label, String unit, double? value, void Function(double?) set) => SizedBox(
        width: 200,
        child: OutlinedButton(
          onPressed: () async {
            final v = await _askNumber(label, label, unit, initial: value);
            if (v != null) changed(() => set(v));
          },
          child: Text('$label: ${value ?? 'set'} $unit'),
        ),
      );

  Widget _ukcTab() {
    final tt = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.all(Lb.s2), children: [
      SectionCard(title: 'Ship', children: [
        Wrap(spacing: Lb.s1, runSpacing: Lb.s1, children: [
          _shipField('Max draft', 'm', p.draft, (v) => p.draft = v),
          _shipField('Beam', 'm', p.beam, (v) => p.beam = v),
          _shipField('Cb', '', p.cb, (v) => p.cb = v),
          _shipField('FWA', 'mm', p.fwaMm, (v) => p.fwaMm = v),
        ]),
        const SizedBox(height: Lb.s1),
        Text('Required UKC: 10 % of the dynamic draft where the depth is under 2 x draft, 20 % from 2 to 5 x draft, or the CATZOC allowance if greater. Follow your company manual where it differs.', style: tt.bodySmall),
      ]),
      const SizedBox(height: Lb.s2),
      for (final (i, l) in p.ukc.indexed) ...[
        Builder(builder: (context) {
          final res = p.ukcResult(l);
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _editUkc(i),
              child: Padding(
                padding: const EdgeInsets.all(Lb.cardPad),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.label.isEmpty ? 'Line ${i + 1}' : l.label, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  if (res == null)
                    const StatusChip(LbStatus.note('Set the ship data above, and this line\'s depth and speed.'))
                  else ...[
                    Text('Dynamic UKC ${res.dynamicUkc.toStringAsFixed(2)} m   to maintain ${res.toMaintain.toStringAsFixed(2)} m', style: lbNum(tt.titleMedium)),
                    const SizedBox(height: 6),
                    StatusChip(res.ok ? const LbStatus.ok('Enough water.') : const LbStatus.error('Not enough: reduce speed, wait for the tide, or re-plan.')),
                    const SizedBox(height: 6),
                    Text('Squat ${res.squat.toStringAsFixed(2)} m, dynamic draft ${res.dynamicDraft.toStringAsFixed(2)} m. ECDIS safety depth and contour ${res.safetyDepth.toStringAsFixed(1)} m, deep contour ${res.deepContour.toStringAsFixed(1)} m.', style: tt.bodySmall),
                  ],
                ]),
              ),
            ),
          );
        }),
        const SizedBox(height: Lb.s1),
      ],
      Align(alignment: Alignment.centerLeft, child: FilledButton.icon(onPressed: () => _editUkc(null), icon: const Icon(Icons.add), label: const Text('Add UKC line'))),
    ]);
  }

  Future<void> _editChart(int? index) async {
    final c = index == null ? ChartItem() : p.charts[index];
    final f = {for (final k in ['type', 'number', 'title', 'scale', 'correctedTo']) k: TextEditingController(text: {'type': c.type, 'number': c.number, 'title': c.title, 'scale': c.scale, 'correctedTo': c.correctedTo}[k])};
    const labels = {'type': 'Type (Paper chart, ENC, Publication)', 'number': 'Number', 'title': 'Title', 'scale': 'Scale', 'correctedTo': 'Corrected to (week / edition)'};
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(index == null ? 'Add chart or publication' : 'Chart or publication'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final k in labels.keys) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: TextField(controller: f[k], decoration: InputDecoration(labelText: labels[k]))),
            ]),
          ),
        ),
        actions: [
          if (index != null) TextButton(onPressed: () => Navigator.pop(ctx, 'delete'), child: const Text('Delete')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'save'), child: const Text('Save')),
        ],
      ),
    );
    if (action == null) return;
    if (action == 'delete') {
      final gone = p.charts[index!];
      changed(() => p.charts.removeAt(index));
      if (mounted) _undoSay(context, 'Chart line deleted.', () => changed(() => p.charts.insert(index.clamp(0, p.charts.length), gone)));
      return;
    }
    c
      ..type = f['type']!.text.trim()
      ..number = f['number']!.text.trim()
      ..title = f['title']!.text.trim()
      ..scale = f['scale']!.text.trim()
      ..correctedTo = f['correctedTo']!.text.trim();
    changed(() {
      if (index == null) p.charts.add(c);
    });
  }

  Widget _chartsTab() {
    final tt = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.all(Lb.s2), children: [
      Wrap(spacing: Lb.s2, runSpacing: Lb.s1, children: [
        FilledButton.icon(onPressed: () => _editChart(null), icon: const Icon(Icons.add), label: const Text('Add')),
        OutlinedButton.icon(
          onPressed: () async {
            final text = await pickText('Chart list', ['txt', 'tsv', 'csv']);
            if (text == null) return;
            final items = chartsFromText(text);
            if (items.isEmpty) {
              if (mounted) _say(context, 'No charts found in that file. It should be tab separated: type, number, title, scale.');
              return;
            }
            changed(() => p.charts.addAll(items));
            if (mounted) _say(context, 'Added ${items.length} charts and publications.');
          },
          icon: const Icon(Icons.file_open_outlined),
          label: const Text('Import list from the chart supplier'),
        ),
      ]),
      const SizedBox(height: Lb.s1),
      Text('Import the list your chart agent or planning station exports for the route, or add items by hand. Record the correction week so the plan shows the folio was up to date.', style: tt.bodySmall),
      const SizedBox(height: Lb.s2),
      for (final (i, c) in p.charts.indexed) ...[
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: Icon(c.type.toLowerCase().contains('pub') ? Icons.menu_book_outlined : Icons.map_outlined),
            title: Text('${c.number}  ${c.title}'),
            subtitle: Text([c.type, c.scale, if (c.correctedTo.isNotEmpty) 'corrected to ${c.correctedTo}'].where((x) => x.isNotEmpty).join('   ')),
            onTap: () => _editChart(i),
          ),
        ),
        const SizedBox(height: 6),
      ],
    ]);
  }

  Future<void> _export(String kind) async {
    final base = safeName(r.name);
    try {
      String? where;
      switch (kind) {
        case 'xlsx':
          final saved = (widget.store?.prefs['xlsxColumns'] as List?)?.cast<String>().toSet();
          where = await saveFile('$base passage plan.xlsx', planToXlsx(p, columns: saved));
        case 'rtz':
          where = await saveFile('$base.rtz', utf8.encode(routeToRtz(r)));
        case 'csv':
          where = await saveFile('$base.csv', utf8.encode(routeToCsv(r)));
        case 'gpx':
          where = await saveFile('$base.gpx', utf8.encode(routeToGpx(r, from: p.info['from'], to: p.info['to'])));
      }
      if (where != null && mounted) _say(context, 'Saved: $where');
    } catch (e) {
      if (mounted) _say(context, 'Could not save the file: $e');
    }
  }

  /// One click: writes the route as GPX and hands it to OpenCPN (Windows),
  /// where it appears in the Route and Mark Manager.
  Future<void> _sendToOpenCpn() async {
    try {
      final gpx = routeToGpx(r, from: p.info['from'], to: p.info['to']);
      var res = await sendToOpenCpn(safeName(r.name), gpx, exePath: widget.store?.prefs['openCpnExe'] as String?);
      if (!mounted) return;
      if (res.opened) {
        _say(context, 'Sent to OpenCPN: look in Route and Mark Manager, Routes.');
        return;
      }
      final find = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('GPX file saved'),
          content: Text('OpenCPN was not found in its usual place.\n\nShow PassPlan where opencpn.exe is (once), or in OpenCPN use Route and Mark Manager, Import GPX, and pick:\n${res.path}'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('OK')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Find OpenCPN')),
          ],
        ),
      );
      if (find != true) return;
      final exe = await pickOpenCpn();
      if (exe == null) return;
      await widget.store?.setPref('openCpnExe', exe);
      res = await sendToOpenCpn(safeName(r.name), gpx, exePath: exe);
      if (mounted) _say(context, res.opened ? 'Sent to OpenCPN: look in Route and Mark Manager, Routes.' : 'That file could not be started. GPX saved: ${res.path}');
    } catch (e) {
      if (mounted) _say(context, 'Could not write the GPX file: $e');
    }
  }

  Future<void> _columns() async {
    final current = ((widget.store?.prefs['xlsxColumns'] as List?)?.cast<String>().toSet()) ?? {for (final c in waypointColumns) c.$1};
    final pick = Set<String>.of(current);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Columns in the Excel waypoint sheet'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final c in waypointColumns)
                  CheckboxListTile(
                    dense: true,
                    value: pick.contains(c.$1),
                    title: Text(c.$2),
                    onChanged: (v) => setLocal(() => v == true ? pick.add(c.$1) : pick.remove(c.$1)),
                  ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok == true) await widget.store?.setPref('xlsxColumns', pick.toList());
  }

  Widget _summaryTab() {
    final tt = Theme.of(context).textTheme;
    final legs = r.legs();
    final etd = UtcInput()..value = r.etd ?? DateTime.now().toUtc();
    return ListView(padding: const EdgeInsets.all(Lb.s2), children: [
      TwoUp(
        SectionCard(title: 'Passage', children: [
          for (final (k, label) in [('name', 'Route name'), ...PassagePlan.infoFields])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextFormField(
                initialValue: k == 'name' ? r.name : (p.info[k] ?? ''),
                decoration: InputDecoration(labelText: label),
                onChanged: (v) {
                  if (k == 'name') {
                    r.name = v;
                  } else {
                    p.info[k] = v;
                  }
                  widget.plans.save(p);
                },
              ),
            ),
        ]),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionCard(title: 'Speed and time', children: [
            Wrap(spacing: Lb.s1, runSpacing: Lb.s1, children: [
              OutlinedButton(
                onPressed: () async {
                  final v = await _askNumber('Planned speed', 'Planned speed', 'kn', initial: r.speed);
                  if (v != null && v > 0) changed(() => r.speed = v);
                },
                child: Text('Planned speed: ${r.speed.toStringAsFixed(1)} kn'),
              ),
              OutlinedButton(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('ETD'),
                      content: SizedBox(width: 420, child: UtcField('Departure', etd)),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('OK')),
                      ],
                    ),
                  );
                  if (ok == true && etd.value != null) changed(() => r.etd = etd.value);
                },
                child: Text(r.etd == null ? 'Set ETD' : 'ETD ${fmtUtc(r.etd!)}'),
              ),
            ]),
            const SizedBox(height: Lb.s2),
            if (r.waypoints.length >= 2) ...[
              ResultHero(label: 'Total distance', value: lbThousands(r.totalDistance, 1), unit: 'nm', caption: 'Steaming time ${fmtHours(r.totalHours)}'),
              if (legs.last.eta != null) ...[const SizedBox(height: Lb.s1), Text('ETA ${fmtUtc(legs.last.eta!)}', style: lbNum(tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)))],
            ] else
              const StatusChip(LbStatus.note('Add at least two waypoints.')),
          ]),
          const SizedBox(height: Lb.s2),
          SectionCard(title: 'Export', children: [
            Wrap(spacing: Lb.s1, runSpacing: Lb.s1, children: [
              FilledButton.icon(onPressed: r.waypoints.length < 2 ? null : () => _export('xlsx'), icon: const Icon(Icons.table_view_outlined), label: const Text('Excel')),
              OutlinedButton.icon(onPressed: r.waypoints.length < 2 ? null : () => _export('rtz'), icon: const Icon(Icons.route_outlined), label: const Text('RTZ for ECDIS')),
              OutlinedButton.icon(onPressed: r.waypoints.length < 2 ? null : () => _export('csv'), icon: const Icon(Icons.list_alt), label: const Text('CSV')),
              OutlinedButton.icon(onPressed: r.waypoints.length < 2 ? null : () => _export('gpx'), icon: const Icon(Icons.sailing_outlined), label: const Text('GPX')),
              FilledButton.tonalIcon(onPressed: r.waypoints.length < 2 ? null : _sendToOpenCpn, icon: const Icon(Icons.send_outlined), label: const Text('Send to OpenCPN')),
              TextButton.icon(onPressed: _columns, icon: const Icon(Icons.view_column_outlined), label: const Text('Choose Excel columns')),
            ]),
            const SizedBox(height: Lb.s1),
            Text('Excel has the Summary, Waypoints, UKC and Charts sheets. Send to OpenCPN writes a GPX route and opens it in OpenCPN on this computer. Always run the route check on the ECDIS: checking against the chart is done there.', style: tt.bodySmall),
          ]),
          const SizedBox(height: Lb.s2),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text('Delete "${r.name}"?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                    ],
                  ),
                );
                if (ok == true) {
                  await widget.plans.delete(p);
                  if (mounted) Navigator.pop(context);
                }
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete this plan'),
            ),
          ),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(r.name),
          actions: [if (widget.store != null) ThemeMenuButton(store: widget.store!), const SizedBox(width: Lb.s1)],
          bottom: TabBar(
            controller: tabs,
            isScrollable: MediaQuery.sizeOf(context).width < 600,
            labelColor: Theme.of(context).appBarTheme.foregroundColor,
            unselectedLabelColor: Theme.of(context).appBarTheme.foregroundColor?.withValues(alpha: 0.75),
            indicatorColor: context.lb.c.brass,
            tabs: const [Tab(text: 'Waypoints'), Tab(text: 'Map'), Tab(text: 'UKC'), Tab(text: 'Charts'), Tab(text: 'Summary and export')],
          ),
        ),
        body: TabBarView(controller: tabs, physics: const NeverScrollableScrollPhysics(), children: [_waypointsTab(), _mapTab(), _ukcTab(), _chartsTab(), _summaryTab()]),
      );
}
