import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/components/components.dart';
import '../ui/nav_fields.dart';
import '../ui/theme/lb_theme.dart';
import '../ui/tool_screen.dart';
import 'common.dart';

// ------------------------------------------------------------ great circle and rhumb line

class GreatCircleTool extends ToolScreen {
  const GreatCircleTool({super.key, super.store, super.useKeypad});
  @override
  State<GreatCircleTool> createState() => GreatCircleState();
}

class GreatCircleState extends ToolState<GreatCircleTool> {
  final fromLat = LatLonInput(true), fromLon = LatLonInput(false), toLat = LatLonInput(true), toLon = LatLonInput(false);
  @override
  String get title => 'Great circle and rhumb line';
  @override
  String get toolKey => 'gc';
  @override
  List<Listenable> get extraListenables => [fromLat.listenable, fromLon.listenable, toLat.listenable, toLon.listenable];
  @override
  Map<String, Object?> saveExtra() => {'a': fromLat.toJson(), 'b': fromLon.toJson(), 'c': toLat.toJson(), 'd': toLon.toJson()};
  @override
  void loadExtra(Map<String, dynamic> j) {
    fromLat.load(j['a']);
    fromLon.load(j['b']);
    toLat.load(j['c']);
    toLon.load(j['d']);
  }

  @override
  void dispose() {
    for (final x in [fromLat, fromLon, toLat, toLon]) {
      x.dispose();
    }
    super.dispose();
  }

  Position? get a => fromLat.value == null || fromLon.value == null ? null : Position(fromLat.value!, fromLon.value!);
  Position? get b => toLat.value == null || toLon.value == null ? null : Position(toLat.value!, toLon.value!);

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'From', children: [LatLonField('Latitude', fromLat), gap, LatLonField('Longitude', fromLon)]),
        gap,
        SectionCard(title: 'To', children: [LatLonField('Latitude', toLat), gap, LatLonField('Longitude', toLon)]),
        gap,
        SectionCard(title: 'Options', children: [
          twoUp(
            NumberField(label: 'Waypoint every', unit: 'nm', controller: tc('step', '300'), required: false),
            NumberField(label: 'Limiting latitude', unit: '°', controller: tc('limit'), required: false, hint: 'Composite GC; empty = none'),
          ),
          gap,
          NumberField(label: 'Speed (for steaming time)', unit: 'kn', controller: tc('speed', '12'), required: false),
        ]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    final p = a, q = b;
    if (p == null || q == null) return needs('Enter both positions.');
    final g = greatCircle(p, q);
    final r = rhumbLine(p, q);
    final lim = lbParse(tc('limit').text);
    final comp = lim == null ? null : compositeGreatCircle(p, q, lim);
    final speed = lbParse(tc('speed').text);
    final step = lbParse(tc('step').text) ?? 300;
    final wps = gcWaypoints(p, q, step.clamp(10, 5000));
    final saving = r.distance - g.distance;
    return [
      SectionCard(children: [
        ResultHero(label: 'Great circle distance', value: lbThousands(g.distance, 1), unit: 'nm', caption: 'Initial course ${fmtBearing(g.initialCourse)}, final ${fmtBearing(g.finalCourse)}'),
        gap,
        ResultHero(label: 'Rhumb line distance', value: lbThousands(r.distance, 1), unit: 'nm', caption: 'Course ${fmtBearing(r.course)}'),
        gap,
        StatusChip(LbStatus.note('The great circle saves ${lbThousands(saving, 1)} nm (${(saving / r.distance * 100).toStringAsFixed(1)} %).')),
        if (speed != null && speed > 0) ...[
          const SizedBox(height: 8),
          Text('At ${speed.toStringAsFixed(1)} kn: GC ${fmtHours(g.distance / speed)}, rhumb ${fmtHours(r.distance / speed)}'),
        ],
        if (comp != null && comp.points.length == 4) ...[
          gap,
          StatusChip(LbStatus.check('Composite track keeping to ${lim!.toStringAsFixed(0)}°: ${lbThousands(comp.distance, 1)} nm, '
              'along the limit from ${fmtLon(comp.points[1].lon)} to ${fmtLon(comp.points[2].lon)}.')),
        ],
      ]),
      gap,
      SectionCard(children: [
        BreakdownTable(title: 'Waypoints', rows: [
          if (g.vertex != null) BreakdownRow('Vertex ${fmtLat(g.vertex!.lat)}', fmtLon(g.vertex!.lon), ''),
          for (final (i, w) in wps.indexed) BreakdownRow('${i == 0 ? 'From' : i == wps.length - 1 ? 'To' : 'WP $i'}  ${fmtLat(w.lat)}', fmtLon(w.lon), ''),
        ]),
      ]),
    ];
  }
}

// ------------------------------------------------------------ dead reckoning

class DeadReckoningTool extends ToolScreen {
  const DeadReckoningTool({super.key, super.store, super.useKeypad});
  @override
  State<DeadReckoningTool> createState() => DeadReckoningState();
}

class DeadReckoningState extends ToolState<DeadReckoningTool> {
  final lat = LatLonInput(true), lon = LatLonInput(false);
  @override
  String get title => 'Dead reckoning';
  @override
  String get toolKey => 'dr';
  @override
  List<Listenable> get extraListenables => [lat.listenable, lon.listenable];
  @override
  Map<String, Object?> saveExtra() => {'a': lat.toJson(), 'b': lon.toJson()};
  @override
  void loadExtra(Map<String, dynamic> j) {
    lat.load(j['a']);
    lon.load(j['b']);
  }

  @override
  void dispose() {
    lat.dispose();
    lon.dispose();
    super.dispose();
  }

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'Last position', children: [LatLonField('Latitude', lat), gap, LatLonField('Longitude', lon)]),
        gap,
        SectionCard(title: 'Run', children: [
          NumberField(label: 'Course (true)', unit: '°', controller: tc('course')),
          gap,
          twoUp(
            NumberField(label: 'Speed', unit: 'kn', controller: tc('speed'), required: false),
            NumberField(label: 'Hours', unit: 'h', controller: tc('hours'), required: false),
          ),
          gap,
          NumberField(label: 'or Distance', unit: 'nm', controller: tc('dist'), required: false, hint: 'Used instead of speed x hours when filled'),
        ]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    final la = lat.value, lo = lon.value, c = lbParse(tc('course').text);
    final d = lbParse(tc('dist').text) ?? ((lbParse(tc('speed').text) ?? 0) * (lbParse(tc('hours').text) ?? 0));
    if (la == null || lo == null || c == null || d <= 0) return needs('Enter the position, course, and distance (or speed and hours).');
    if (c < 0 || c >= 360) return needs('Course is 000 to 359.9°.', error: true);
    final p = rhumbDestination(Position(la, lo), c, d);
    final ps = planeSailing(c, d);
    return [
      SectionCard(children: [
        ResultHero(label: 'DR latitude', value: fmtLat(p.lat), unit: ''),
        gap,
        ResultHero(label: 'DR longitude', value: fmtLon(p.lon), unit: ''),
        gap,
        Text('${lbThousands(d, 1)} nm on ${fmtBearing(c)} (Mercator sailing)'),
      ]),
      gap,
      SectionCard(children: [
        BreakdownTable(rows: [
          BreakdownRow('Difference of latitude', '${ps.dLat.abs().toStringAsFixed(1)} ${ps.dLat >= 0 ? 'N' : 'S'}', "'"),
          BreakdownRow('Departure', '${ps.departure.abs().toStringAsFixed(1)} ${ps.departure >= 0 ? 'E' : 'W'}', 'nm'),
          BreakdownRow('Difference of longitude', '${(dLong(lo, p.lon) * 60).abs().toStringAsFixed(1)} ${dLong(lo, p.lon) >= 0 ? 'E' : 'W'}', "'"),
        ]),
      ]),
    ];
  }
}

// ------------------------------------------------------------ ETA

enum EtaMode { arrival, speed, scenarios, progress }

class EtaTool extends ToolScreen {
  const EtaTool({super.key, super.store, super.useKeypad});
  @override
  State<EtaTool> createState() => EtaState();
}

class EtaState extends ToolState<EtaTool> {
  EtaMode mode = EtaMode.arrival;
  final dep = UtcInput(), arr = UtcInput(), now = UtcInput();
  int depZone = 0, arrZone = 0;
  final saved = <Map<String, Object?>>[];

  @override
  String get title => 'ETA calculator';
  @override
  String get toolKey => 'eta';
  @override
  List<Listenable> get extraListenables => [dep.listenable, arr.listenable, now.listenable];
  Map<String, Object?> _state() => {'mode': mode.name, 'dep': dep.toJson(), 'arr': arr.toJson(), 'now': now.toJson(), 'dz': depZone, 'az': arrZone};
  @override
  Map<String, Object?> saveExtra() => {..._state(), 'saved': saved};
  void _apply(Map<dynamic, dynamic> j) {
    mode = EtaMode.values.asNameMap()[j['mode']] ?? EtaMode.arrival;
    dep.load(j['dep']);
    arr.load(j['arr']);
    now.load(j['now']);
    depZone = (j['dz'] as num?)?.toInt() ?? 0;
    arrZone = (j['az'] as num?)?.toInt() ?? 0;
  }

  @override
  void loadExtra(Map<String, dynamic> j) {
    _apply(j);
    saved
      ..clear()
      ..addAll([for (final x in (j['saved'] as List? ?? const [])) Map<String, Object?>.from(x as Map)]);
  }

  @override
  void dispose() {
    dep.dispose();
    arr.dispose();
    now.dispose();
    super.dispose();
  }

  Future<void> saveCalculation() async {
    final name = TextEditingController(text: 'Passage ${saved.length + 1}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save this calculation'),
        content: SizedBox(width: 360, child: TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Name (port, voyage)'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    set(() => saved.insert(0, {'name': name.text.trim().isEmpty ? 'Passage' : name.text.trim(), 'texts': snapshotTexts(), ..._state()}));
  }

  void loadSaved(Map<String, Object?> x) => set(() {
        restoreTexts((x['texts'] as Map?) ?? const {});
        _apply(x);
      });

  Widget _zone(String label, int value, ValueChanged<int> on) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 6),
        DropdownButtonFormField<int>(
          initialValue: value,
          key: ValueKey('$label$value'),
          isExpanded: true,
          style: Theme.of(context).textTheme.bodyLarge,
          items: [for (final z in worldZones) DropdownMenuItem(value: z, child: Text(zoneName(z)))],
          onChanged: (v) => set(() => on(v ?? 0)),
        ),
      ]);

  static const _modes = {
    EtaMode.arrival: 'Arrival time',
    EtaMode.speed: 'Required speed',
    EtaMode.scenarios: 'Scenarios',
    EtaMode.progress: 'Voyage progress',
  };

  @override
  List<Widget> inputs(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final progress = mode == EtaMode.progress;
    return [
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in _modes.entries) ChoiceChip(label: Text(e.value), selected: mode == e.key, showCheckmark: false, onSelected: (_) => set(() => mode = e.key)),
      ]),
      const SizedBox(height: 6),
      Text(
        switch (mode) {
          EtaMode.arrival => 'When will we arrive?',
          EtaMode.speed => 'What speed makes the pilot time or laycan?',
          EtaMode.scenarios => 'See how a change of speed or a delay moves the arrival, before you commit.',
          EtaMode.progress => 'Update the distance still to go: see the new ETA and whether you are ahead of or behind the plan.',
        },
        style: tt.bodySmall,
      ),
      gap,
      SectionCard(title: progress ? 'The plan' : 'Passage details', children: [
        twoUp(
          NumberField(label: progress ? 'Total distance' : 'Distance', unit: 'nm', controller: tc('dist')),
          mode == EtaMode.speed ? const SizedBox() : NumberField(label: progress ? 'Planned speed' : 'Speed', unit: 'kn', controller: tc('speed')),
        ),
        gap,
        UtcField('Departure date and time', dep, note: 'Local time at the departure port (${zoneName(depZone)}).'),
        gap,
        twoUp(_zone('Departure zone', depZone, (v) => depZone = v), _zone('Arrival zone', arrZone, (v) => arrZone = v)),
        if (mode == EtaMode.speed) ...[gap, UtcField('Required arrival', arr, note: 'Local time at the arrival port (${zoneName(arrZone)}).')],
        if (mode == EtaMode.arrival || mode == EtaMode.speed || mode == EtaMode.scenarios) ...[
          gap,
          NumberField(label: 'Expected delay (waiting, slow steaming, canal)', unit: 'h', controller: tc('delay', '0'), required: false),
        ],
      ]),
      if (progress) ...[
        gap,
        SectionCard(title: 'Now', children: [
          UtcField('Time now', now),
          gap,
          NumberField(label: 'Distance still to go', unit: 'nm', controller: tc('remain')),
        ]),
      ],
      gap,
      Row(children: [
        OutlinedButton.icon(onPressed: saveCalculation, icon: const Icon(Icons.bookmark_add_outlined), label: const Text('Save calculation')),
      ]),
      if (saved.isNotEmpty) ...[
        gap,
        SectionCard(title: 'Saved', padding: const EdgeInsets.fromLTRB(20, 20, 8, 8), children: [
          for (final (i, x) in saved.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.bookmark_outline),
              title: Text('${x['name']}'),
              subtitle: Text(_modes[EtaMode.values.asNameMap()[x['mode']] ?? EtaMode.arrival]!),
              onTap: () => loadSaved(x),
              trailing: IconButton(
                tooltip: 'Delete (Undo brings it back)',
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  final gone = saved[i];
                  set(() => saved.removeAt(i));
                  undoToast(context, 'Saved passage deleted.', () => set(() => saved.insert(i.clamp(0, saved.length), gone)));
                },
              ),
            ),
        ]),
      ],
    ];
  }

  String _when(EtaResult e) => '${fmtClock(e.etaLocal)}  ${fmtDay(e.etaLocal)}';
  String _dur(double h) {
    final mins = (h.abs() * 60).round();
    final d = mins ~/ 1440, hh = (mins % 1440) ~/ 60, mm = mins % 60;
    return '${d > 0 ? '${d}d ' : ''}${hh}h ${two(mm)}m';
  }

  @override
  List<Widget> results(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final d = lbParse(tc('dist').text), v = lbParse(tc('speed').text), t0 = dep.value, delay = lbParse(tc('delay').text) ?? 0;
    if (d == null || t0 == null || d <= 0) return needs('Enter the distance and the departure time.');
    final depLocal = DateTime(t0.year, t0.month, t0.day, t0.hour, t0.minute, t0.second);
    switch (mode) {
      case EtaMode.arrival:
        if (v == null || v <= 0) return needs('Enter the speed.');
        final e = arrival(distance: d, speed: v, departureLocal: depLocal, departureZone: depZone, arrivalZone: arrZone, delayHours: delay);
        return [
          SectionCard(children: [
            ResultHero(label: 'Estimated arrival, ${zoneName(arrZone)}', value: fmtClock(e.etaLocal), unit: '', caption: fmtDay(e.etaLocal)),
            gap,
            Text('Passage: ${_dur(e.hours)}${delay > 0 ? ' (with ${_dur(delay)} delay)' : ''}', style: lbNum(tt.titleMedium)),
            const SizedBox(height: 6),
            Text(fmtUtc(e.etaUtc), style: lbNum(tt.bodySmall)),
          ]),
        ];
      case EtaMode.speed:
        final a = arr.value;
        if (a == null) return needs('Enter the required arrival time.');
        final need = requiredSpeed(distance: d, departureLocal: depLocal, departureZone: depZone, arrivalLocal: DateTime(a.year, a.month, a.day, a.hour, a.minute), arrivalZone: arrZone, delayHours: delay);
        if (need == null) return needs('The arrival must be after the departure (and the delay).', error: true);
        return [
          SectionCard(children: [
            ResultHero(label: 'Speed required', value: need.toStringAsFixed(2), unit: 'kn', caption: 'Steaming time ${_dur(d / need)}'),
            if (need > 25) ...[gap, const StatusChip(LbStatus.check('More than 25 knots: check the times and zones.'))],
          ]),
        ];
      case EtaMode.scenarios:
        if (v == null || v <= 0) return needs('Enter the planned speed.');
        final list = scenarios(distance: d, baseSpeed: v, speeds: [for (final x in [-2.0, -1.0, -0.5, 0.0, 0.5, 1.0, 2.0]) v + x], departureLocal: depLocal, departureZone: depZone, arrivalZone: arrZone, delayHours: delay);
        final base = arrival(distance: d, speed: v, departureLocal: depLocal, departureZone: depZone, arrivalZone: arrZone);
        return [
          SectionCard(children: [
            ResultHero(label: 'Plan: ${v.toStringAsFixed(1)} kn, no delay', value: fmtClock(base.etaLocal), unit: '', caption: '${fmtDay(base.etaLocal)}, ${zoneName(arrZone)}'),
          ]),
          gap,
          SectionCard(children: [
            BreakdownTable(initiallyOpen: true, title: delay > 0 ? 'With ${_dur(delay)} delay' : 'Change of speed', rows: [
              for (final s in list)
                BreakdownRow('${s.speed.toStringAsFixed(1)} kn   ${_when(s.eta)}', s.differenceHours.abs() < 1 / 120 ? 'as plan' : '${s.differenceHours > 0 ? '+' : '-'}${_dur(s.differenceHours)}', '', strong: (s.speed - v).abs() < 1e-9),
            ]),
            const SizedBox(height: 6),
            Text('Plus = later than the plan. Set a delay on the left to see its effect at each speed.', style: tt.bodySmall),
          ]),
        ];
      case EtaMode.progress:
        final n = now.value, rem = lbParse(tc('remain').text);
        if (v == null || v <= 0 || n == null || rem == null) return needs('Enter the planned speed, the time now and the distance still to go.');
        final depUtc = toUtc(depLocal, depZone);
        if (!n.isAfter(depUtc)) return needs('The time now must be after the departure.', error: true);
        if (rem > d) return needs('The distance to go is more than the total distance.', error: true);
        final p = progress(totalDistance: d, plannedSpeed: v, departureUtc: depUtc, nowUtc: n, remaining: rem, arrivalZone: arrZone);
        final onPlan = p.aheadHours.abs() < 1 / 60;
        return [
          SectionCard(children: [
            ResultHero(
              label: onPlan ? 'On the plan' : (p.aheadHours > 0 ? 'Ahead of the plan' : 'Behind the plan'),
              value: onPlan ? '0h 00m' : _dur(p.aheadHours),
              unit: '',
              status: p.aheadHours < -1 / 60 && p.speedToKeepPlan != null
                  ? LbStatus.check('To keep the planned ETA: ${p.speedToKeepPlan!.toStringAsFixed(1)} kn from here.')
                  : const LbStatus.ok('The planned ETA holds.'),
            ),
            gap,
            LinearProgressIndicator(value: (p.distanceMade / d).clamp(0.0, 1.0), minHeight: 8, borderRadius: BorderRadius.circular(999)),
            const SizedBox(height: 6),
            Text('${lbThousands(p.distanceMade, 1)} nm made, ${lbThousands(rem, 1)} nm to go', style: lbNum(tt.bodyMedium)),
          ]),
          gap,
          SectionCard(children: [
            BreakdownTable(initiallyOpen: true, title: 'ETA, ${zoneName(arrZone)}', rows: [
              BreakdownRow('Planned ETA', _when(p.planned), ''),
              BreakdownRow('New ETA at the planned ${v.toStringAsFixed(1)} kn', _when(p.etaAtPlannedSpeed), '', strong: true),
              BreakdownRow('New ETA at the average made good', _when(p.etaAtAverageSpeed), ''),
              BreakdownRow('Average speed since departure', p.averageSpeed.toStringAsFixed(2), 'kn'),
              BreakdownRow('Time under way', _dur(p.elapsedHours), ''),
            ]),
          ]),
        ];
    }
  }
}
