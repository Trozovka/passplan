import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/components/components.dart';
import '../ui/nav_fields.dart';
import '../ui/tool_screen.dart';
import 'common.dart';

// ------------------------------------------------------------ current

enum CurrentMode { madeGood, steer, steerAndSpeed, setDrift }

class CurrentTool extends ToolScreen {
  const CurrentTool({super.key, super.store, super.useKeypad});
  @override
  State<CurrentTool> createState() => CurrentState();
}

class CurrentState extends ToolState<CurrentTool> {
  CurrentMode mode = CurrentMode.steer;
  @override
  String get title => 'Current and course to steer';
  @override
  String get toolKey => 'current';
  @override
  Map<String, Object?> saveExtra() => {'mode': mode.name};
  @override
  void loadExtra(Map<String, dynamic> j) => mode = CurrentMode.values.asNameMap()[j['mode']] ?? CurrentMode.steer;

  static const _labels = {
    CurrentMode.steer: 'Course to steer',
    CurrentMode.steerAndSpeed: 'Course and speed to use',
    CurrentMode.madeGood: 'Track made good',
    CurrentMode.setDrift: 'Set and drift',
  };

  @override
  List<Widget> inputs(BuildContext context) => [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in _labels.entries)
            ChoiceChip(label: Text(e.value), selected: mode == e.key, showCheckmark: false, onSelected: (_) => set(() => mode = e.key)),
        ]),
        gap,
        if (mode == CurrentMode.setDrift)
          SectionCard(title: 'DR to fix', children: [
            NumberField(label: 'Bearing of the fix from the DR', unit: '°', controller: tc('fb')),
            gap,
            twoUp(NumberField(label: 'Distance DR to fix', unit: 'nm', controller: tc('fd')), NumberField(label: 'Hours since last fix', unit: 'h', controller: tc('fh'))),
          ])
        else ...[
          SectionCard(title: 'Current', children: [
            twoUp(NumberField(label: 'Set (towards)', unit: '°', controller: tc('set')), NumberField(label: 'Drift', unit: 'kn', controller: tc('drift'))),
          ]),
          gap,
          SectionCard(title: 'Ship', children: [
            if (mode == CurrentMode.madeGood)
              twoUp(NumberField(label: 'Course steered', unit: '°', controller: tc('cse')), NumberField(label: 'Speed through water', unit: 'kn', controller: tc('stw')))
            else if (mode == CurrentMode.steer)
              twoUp(NumberField(label: 'Track wanted', unit: '°', controller: tc('trk')), NumberField(label: 'Speed through water', unit: 'kn', controller: tc('stw')))
            else
              twoUp(NumberField(label: 'Track wanted', unit: '°', controller: tc('trk')), NumberField(label: 'Speed over ground wanted', unit: 'kn', controller: tc('sog'))),
          ]),
        ],
      ];

  @override
  List<Widget> results(BuildContext context) {
    double? v(String k) => lbParse(tc(k).text);
    switch (mode) {
      case CurrentMode.setDrift:
        if (v('fb') == null || v('fd') == null || (v('fh') ?? 0) <= 0) return needs('Enter bearing and distance of the fix from the DR, and the hours.');
        final s = setAndDrift(drToFixBearing: v('fb')!, drToFixDistance: v('fd')!, hours: v('fh')!);
        return [SectionCard(children: [ResultHero(label: 'Set', value: fmtBearing(s.dir), unit: ''), gap, ResultHero(label: 'Drift', value: s.speed.toStringAsFixed(2), unit: 'kn')])];
      case CurrentMode.madeGood:
        if ([v('set'), v('drift'), v('cse'), v('stw')].contains(null)) return needs('Enter the current and the course and speed.');
        final g = madeGood(Vec(v('cse')!, v('stw')!), Vec(v('set')!, v('drift')!));
        return [SectionCard(children: [ResultHero(label: 'Track made good', value: fmtBearing(g.dir), unit: ''), gap, ResultHero(label: 'Speed made good', value: g.speed.toStringAsFixed(2), unit: 'kn')])];
      case CurrentMode.steer:
        if ([v('set'), v('drift'), v('trk'), v('stw')].contains(null)) return needs('Enter the current, the track wanted and the speed.');
        final r = courseToSteer(v('trk')!, v('stw')!, Vec(v('set')!, v('drift')!));
        if (r == null) return needs('The current is too strong to make this track at this speed.', error: true);
        return [
          SectionCard(children: [
            ResultHero(label: 'Course to steer', value: fmtBearing(r.steer), unit: ''),
            gap,
            ResultHero(label: 'Speed made good', value: r.speedMadeGood.toStringAsFixed(2), unit: 'kn'),
            gap,
            StatusChip(LbStatus.note('Allowance ${(r.steer - v('trk')!).abs().toStringAsFixed(1)}° into the current.')),
          ]),
        ];
      case CurrentMode.steerAndSpeed:
        if ([v('set'), v('drift'), v('trk'), v('sog')].contains(null)) return needs('Enter the current, the track and the speed over ground wanted.');
        final r = courseAndSpeedToUse(v('trk')!, v('sog')!, Vec(v('set')!, v('drift')!));
        return [SectionCard(children: [ResultHero(label: 'Course to steer', value: fmtBearing(r.dir), unit: ''), gap, ResultHero(label: 'Speed through water', value: r.speed.toStringAsFixed(2), unit: 'kn')])];
    }
  }
}

// ------------------------------------------------------------ true wind

class WindTool extends ToolScreen {
  const WindTool({super.key, super.store, super.useKeypad});
  @override
  State<WindTool> createState() => WindState();
}

class WindState extends ToolState<WindTool> {
  bool starboard = true;
  @override
  String get title => 'True wind';
  @override
  String get toolKey => 'wind';
  @override
  Map<String, Object?> saveExtra() => {'stbd': starboard};
  @override
  void loadExtra(Map<String, dynamic> j) => starboard = j['stbd'] != false;

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'Ship', children: [
          twoUp(NumberField(label: 'Heading (true)', unit: '°', controller: tc('hdg')), NumberField(label: 'Speed', unit: 'kn', controller: tc('spd'))),
        ]),
        gap,
        SectionCard(title: 'Apparent wind (felt on board)', children: [
          twoUp(NumberField(label: 'Angle off the bow', unit: '°', controller: tc('rel')), NumberField(label: 'Speed', unit: 'kn', controller: tc('aws'))),
          gap,
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: true, label: Text('Starboard side')), ButtonSegment(value: false, label: Text('Port side'))],
            selected: {starboard},
            onSelectionChanged: (s) => set(() => starboard = s.first),
          ),
        ]),
      ];

  static String beaufort(double kn) {
    const limits = [1, 4, 7, 11, 17, 22, 28, 34, 41, 48, 56, 64];
    for (var i = 0; i < limits.length; i++) {
      if (kn < limits[i]) return 'Force $i';
    }
    return 'Force 12';
  }

  @override
  List<Widget> results(BuildContext context) {
    final h = lbParse(tc('hdg').text), s = lbParse(tc('spd').text), r = lbParse(tc('rel').text), a = lbParse(tc('aws').text);
    if ([h, s, r, a].contains(null)) return needs('Enter heading, speed and the apparent wind.');
    if (r! > 180) return needs('Angle off the bow is 0 to 180°; choose the side below.', error: true);
    final w = trueWind(heading: h!, shipSpeed: s!, relative: starboard ? r : -r, apparentSpeed: a!);
    return [
      SectionCard(children: [
        ResultHero(label: 'True wind from', value: fmtBearing(w.dirFrom), unit: ''),
        gap,
        ResultHero(label: 'True wind speed', value: w.speed.toStringAsFixed(1), unit: 'kn', caption: beaufort(w.speed)),
      ]),
    ];
  }
}

// ------------------------------------------------------------ radar CPA

class CpaTool extends ToolScreen {
  const CpaTool({super.key, super.store, super.useKeypad});
  @override
  State<CpaTool> createState() => CpaState();
}

class CpaState extends ToolState<CpaTool> {
  @override
  String get title => 'Radar plot: CPA and TCPA';
  @override
  String get toolKey => 'cpa';
  @override
  List<List<Object>>? get guide => const [
        ['Type your own course and speed.'],
        ['Plot the target twice: true bearing and range each time, and the minutes between the two plots. Six minutes is the usual interval.'],
        ['The answer gives CPA and TCPA, the target\'s course and speed, and whether she crosses ahead.'],
      ];
  @override
  String? get guideNote => 'A check on the radar and ARPA, not a replacement for them.';

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'Own ship', children: [
          twoUp(NumberField(label: 'Course', unit: '°', controller: tc('oc')), NumberField(label: 'Speed', unit: 'kn', controller: tc('os'))),
        ]),
        gap,
        SectionCard(title: 'Target, first plot', children: [
          twoUp(NumberField(label: 'True bearing', unit: '°', controller: tc('b1')), NumberField(label: 'Range', unit: 'nm', controller: tc('r1'))),
        ]),
        gap,
        SectionCard(title: 'Target, second plot', children: [
          twoUp(NumberField(label: 'True bearing', unit: '°', controller: tc('b2')), NumberField(label: 'Range', unit: 'nm', controller: tc('r2'))),
          gap,
          NumberField(label: 'Minutes between plots', unit: 'min', controller: tc('min', '6')),
        ]),
        gap,
        SectionCard(children: [NumberField(label: 'Minimum CPA you accept', unit: 'nm', controller: tc('limit', '2'), required: false)]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    double? v(String k) => lbParse(tc(k).text);
    if (['oc', 'os', 'b1', 'r1', 'b2', 'r2', 'min'].any((k) => v(k) == null) || v('min')! <= 0) return needs('Enter own course and speed and both plots.');
    final c = cpaFromPlots(b1: v('b1')!, r1: v('r1')!, b2: v('b2')!, r2: v('r2')!, minutes: v('min')!, own: Vec(v('oc')!, v('os')!));
    final lim = v('limit') ?? 2;
    final passed = c.tcpaHours < 0;
    return [
      SectionCard(children: [
        ResultHero(label: 'CPA', value: c.cpa.toStringAsFixed(2), unit: 'nm', caption: 'bearing ${fmtBearing(c.bearingAtCpa)} at CPA'),
        gap,
        ResultHero(label: 'TCPA', value: passed ? 'passed' : (c.tcpaHours * 60).toStringAsFixed(1), unit: passed ? '' : 'min'),
        gap,
        StatusChip(passed
            ? const LbStatus.note('The target is opening: CPA already passed.')
            : c.cpa < lim
                ? LbStatus.error('CPA under ${lim.toStringAsFixed(1)} nm. Risk of collision: act in good time (COLREGs Rules 7, 8).')
                : LbStatus.ok('CPA more than ${lim.toStringAsFixed(1)} nm.')),
      ]),
      gap,
      SectionCard(children: [
        BreakdownTable(initiallyOpen: true, rows: [
          BreakdownRow('Target true course', fmtBearing(c.target.dir), ''),
          BreakdownRow('Target speed', c.target.speed.toStringAsFixed(1), 'kn'),
          BreakdownRow('Relative motion', fmtBearing(c.relative.dir), ''),
          BreakdownRow('Relative speed', c.relative.speed.toStringAsFixed(1), 'kn'),
          BreakdownRow('Bow crossing range', c.bcr == null ? 'does not cross ahead' : c.bcr!.toStringAsFixed(2), c.bcr == null ? '' : 'nm'),
          if (c.bcr != null && c.bctHours != null) BreakdownRow('Time to bow crossing', (c.bctHours! * 60).toStringAsFixed(1), 'min'),
        ]),
      ]),
    ];
  }
}
