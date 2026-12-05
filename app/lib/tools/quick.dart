import 'dart:math' as m;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/components/components.dart';
import '../ui/nav_fields.dart';
import '../ui/tool_screen.dart';
import 'common.dart';

String _hm(double hours) {
  final mins = (hours * 60).round();
  return '${mins ~/ 60} h ${two(mins % 60)} min';
}

// ------------------------------------------------------------ speed, distance, time

class SdtTool extends ToolScreen {
  const SdtTool({super.key, super.store, super.useKeypad});
  @override
  State<SdtTool> createState() => SdtState();
}

class SdtState extends ToolState<SdtTool> {
  @override
  String get title => 'Speed, distance, time';
  @override
  String get toolKey => 'sdt';
  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'Fill any two, leave the third empty', children: [
          NumberField(label: 'Speed', unit: 'kn', controller: tc('v'), required: false),
          gap,
          NumberField(label: 'Distance', unit: 'nm', controller: tc('d'), required: false),
          gap,
          twoUp(NumberField(label: 'Time: hours', unit: 'h', controller: tc('h'), required: false), NumberField(label: 'minutes', unit: 'min', controller: tc('mi'), required: false)),
        ]),
      ];
  @override
  List<Widget> results(BuildContext context) {
    final v = lbParse(tc('v').text), d = lbParse(tc('d').text);
    final hh = lbParse(tc('h').text), mi = lbParse(tc('mi').text);
    final t = hh == null && mi == null ? null : (hh ?? 0) + (mi ?? 0) / 60;
    if ([v, d, t].where((x) => x != null).length != 2) return needs('Fill exactly two of the three.');
    final r = speedDistanceTime(speed: v, distance: d, hours: t);
    if (r == null) return needs('Speed and time must be more than zero.', error: true);
    return [
      SectionCard(children: [
        if (v == null) ResultHero(label: 'Speed', value: r.speed.toStringAsFixed(2), unit: 'kn'),
        if (d == null) ResultHero(label: 'Distance', value: r.distance.toStringAsFixed(1), unit: 'nm'),
        if (t == null) ResultHero(label: 'Time', value: _hm(r.hours), unit: '', caption: '${r.hours.toStringAsFixed(2)} hours'),
      ]),
    ];
  }
}

// ------------------------------------------------------------ course conversion

class CourseTool extends ToolScreen {
  const CourseTool({super.key, super.store, super.useKeypad});
  @override
  State<CourseTool> createState() => CourseState();
}

class CourseState extends ToolState<CourseTool> {
  @override
  String get title => 'True, magnetic, compass';
  @override
  String get toolKey => 'tmc';
  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'The course or bearing you have (one of the three)', children: [
          NumberField(label: 'True', unit: '°', controller: tc('t'), required: false),
          gap,
          NumberField(label: 'Magnetic', unit: '°', controller: tc('m'), required: false),
          gap,
          NumberField(label: 'Compass', unit: '°', controller: tc('c'), required: false),
        ]),
        gap,
        SectionCard(title: 'Corrections', children: [
          twoUp(
            NumberField(label: 'Variation', unit: '°', controller: tc('var', '0'), allowNegative: true, hint: 'East +, West -'),
            NumberField(label: 'Deviation', unit: '°', controller: tc('dev', '0'), allowNegative: true, hint: 'East +, West -'),
          ),
        ]),
      ];
  @override
  List<Widget> results(BuildContext context) {
    final t = lbParse(tc('t').text), mg = lbParse(tc('m').text), c = lbParse(tc('c').text);
    if ([t, mg, c].where((x) => x != null).length != 1) return needs('Enter one of the three: true, magnetic or compass.');
    final r = courses(trueCourse: t, magnetic: mg, compass: c, variation: lbParse(tc('var').text) ?? 0, deviation: lbParse(tc('dev').text) ?? 0);
    String ew(double x) => x == 0 ? '0°' : '${x.abs().toStringAsFixed(1)}° ${x > 0 ? 'E' : 'W'}';
    final v = lbParse(tc('var').text) ?? 0, d = lbParse(tc('dev').text) ?? 0;
    return [
      SectionCard(children: [
        BreakdownTable(initiallyOpen: true, rows: [
          BreakdownRow('Compass', fmtBearing(r.compass), '', strong: c == null),
          BreakdownRow('Deviation', ew(d), ''),
          BreakdownRow('Magnetic', fmtBearing(r.mag), '', strong: mg == null),
          BreakdownRow('Variation', ew(v), ''),
          BreakdownRow('True', fmtBearing(r.t), '', strong: t == null),
          BreakdownRow('Compass error (variation + deviation)', ew(v + d), ''),
        ]),
      ]),
      gap,
      const StatusChip(LbStatus.note('Compass to true: add east, subtract west. True to compass: the other way.')),
    ];
  }
}

// ------------------------------------------------------------ wheel-over, turning and stopping

class TurnTool extends ToolScreen {
  const TurnTool({super.key, super.store, super.useKeypad});
  @override
  State<TurnTool> createState() => TurnState();
}

class TurnState extends ToolState<TurnTool> {
  @override
  String get title => 'Wheel-over, turning and stopping';
  @override
  String get toolKey => 'turn';
  @override
  List<List<Object>>? get guide => const [
        ['Type the present course and the next course.'],
        ['Give the turn radius you plan, or the rate of turn with the speed. Add the run before she starts to turn, from the manoeuvring booklet (about one ship\'s length).'],
        ['The answer is how far before the waypoint to put the wheel over, and how far off the new track to draw the wheel-over line.'],
        ['Stopping is optional: it scales your own crash-stop trial to the present speed and displacement.'],
      ];
  double? v(String k) => lbParse(tc(k).text);

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'The alteration', children: [
          twoUp(NumberField(label: 'Present course', unit: '°', controller: tc('c1')), NumberField(label: 'Next course', unit: '°', controller: tc('c2'))),
          gap,
          NumberField(label: 'Speed in the turn', unit: 'kn', controller: tc('spd'), required: false),
        ]),
        gap,
        SectionCard(title: 'The turn (give the radius or the rate of turn)', children: [
          twoUp(NumberField(label: 'Turn radius', unit: 'nm', controller: tc('r'), required: false), NumberField(label: 'Rate of turn', unit: '°/min', controller: tc('rot'), required: false)),
          gap,
          NumberField(label: 'Run before she starts to turn', unit: 'm', controller: tc('f'), required: false, hint: 'From the manoeuvring booklet; about one ship\'s length'),
        ]),
        gap,
        SectionCard(title: 'Stopping (optional, from the crash-stop trial)', children: [
          twoUp(NumberField(label: 'Trial stopping distance', unit: 'nm', controller: tc('sd'), required: false), NumberField(label: 'Trial speed', unit: 'kn', controller: tc('sv'), required: false)),
          gap,
          twoUp(NumberField(label: 'Trial displacement', unit: 'mt', controller: tc('sdisp'), required: false), NumberField(label: 'Displacement now', unit: 'mt', controller: tc('disp'), required: false)),
          gap,
          NumberField(label: 'Speed now', unit: 'kn', controller: tc('snow'), required: false),
        ]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    final out = <Widget>[];
    final c1 = v('c1'), c2 = v('c2'), spd = v('spd');
    var r = v('r');
    final rot = v('rot');
    if (c1 != null && c2 != null) {
      if (r == null && rot != null && spd != null && rot > 0) r = turnRadius(speed: spd, rot: rot);
      if (r == null) {
        out.addAll(needs('Give the turn radius, or the rate of turn and the speed.'));
      } else {
        final t = planTurn(oldCourse: c1, newCourse: c2, radius: r, headReach: (v('f') ?? 0) / 1852);
        if (t == null) {
          out.addAll(needs('The two courses are the same, or the turn is a full reversal.', error: true));
        } else {
          String cab(double nm) => '${nm.toStringAsFixed(2)} nm (${(nm * 10).toStringAsFixed(1)} cables)';
          out.addAll([
            SectionCard(children: [
              ResultHero(label: 'Wheel over before the waypoint', value: t.wheelOverBeforeWp.toStringAsFixed(2), unit: 'nm', caption: '${(t.wheelOverBeforeWp * 10).toStringAsFixed(1)} cables, ${(t.wheelOverBeforeWp * 1852).round()} m. Turn of ${t.angle.toStringAsFixed(0)}° to ${t.toStarboard ? 'starboard' : 'port'}.'),
            ]),
            gap,
            SectionCard(children: [
              BreakdownTable(initiallyOpen: true, rows: [
                BreakdownRow('Turn radius', r.toStringAsFixed(2), 'nm'),
                if (spd != null) BreakdownRow('Rate of turn needed', rateOfTurn(speed: spd, radius: r).toStringAsFixed(1), '°/min'),
                BreakdownRow('Wheel-over line: distance off the new track', cab(t.wheelOverOffNewTrack), ''),
                BreakdownRow('Advance', cab(t.advance), ''),
                BreakdownRow('Transfer', cab(t.transfer), ''),
                BreakdownRow('Distance on the curve', t.arc.toStringAsFixed(2), 'nm'),
                if (spd != null && spd > 0) BreakdownRow('Time in the turn', (t.arc / spd * 60).toStringAsFixed(1), 'min'),
              ]),
            ]),
            gap,
            const StatusChip(LbStatus.note('Constant-radius turn, as drawn for wheel-over lines. Draw the wheel-over line parallel to the new track at the distance shown. Wind, current, shallow water and loading change the real turn.')),
          ]);
        }
      }
    }
    final sd = v('sd'), sv = v('sv'), now = v('snow') ?? spd;
    if (sd != null && sv != null && sv > 0 && now != null) {
      final dT = v('sdisp'), dN = v('disp');
      final s = stoppingEstimate(trialDistance: sd, trialSpeed: sv, speed: now, trialDisplacement: dT ?? 1, displacement: dT != null && dN != null ? dN : (dT ?? 1));
      out.addAll([
        if (out.isNotEmpty) gap,
        SectionCard(children: [
          ResultHero(label: 'Stopping distance at ${now.toStringAsFixed(1)} kn (estimate)', value: s.distance.toStringAsFixed(2), unit: 'nm', caption: 'About ${s.minutes.toStringAsFixed(0)} min. ${(s.distance * 10).toStringAsFixed(1)} cables.'),
          gap,
          const StatusChip(LbStatus.note('Scaled from your trial: distance x displacement ratio x speed ratio squared. An estimate only; the wheelhouse poster is the reference.')),
        ]),
      ]);
    }
    return out.isEmpty ? needs('Enter the two courses and the turn, or the stopping trial figures.') : out;
  }
}

// ------------------------------------------------------------ cross-track distance

class XtdTool extends ToolScreen {
  const XtdTool({super.key, super.store, super.useKeypad});
  @override
  State<XtdTool> createState() => XtdState();
}

class XtdState extends ToolState<XtdTool> {
  final aLat = LatLonInput(true), aLon = LatLonInput(false), bLat = LatLonInput(true), bLon = LatLonInput(false), sLat = LatLonInput(true), sLon = LatLonInput(false);
  List<LatLonInput> get _all => [aLat, aLon, bLat, bLon, sLat, sLon];
  @override
  String get title => 'Cross-track distance';
  @override
  String get toolKey => 'xtd';
  @override
  List<Listenable> get extraListenables => [for (final x in _all) x.listenable];
  @override
  Map<String, Object?> saveExtra() => {for (final (i, x) in _all.indexed) 'p$i': x.toJson()};
  @override
  void loadExtra(Map<String, dynamic> j) {
    for (final (i, x) in _all.indexed) {
      x.load(j['p$i']);
    }
  }

  @override
  void dispose() {
    for (final x in _all) {
      x.dispose();
    }
    super.dispose();
  }

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'Leg: from waypoint', children: [LatLonField('Latitude', aLat), gap, LatLonField('Longitude', aLon)]),
        gap,
        SectionCard(title: 'Leg: to waypoint', children: [LatLonField('Latitude', bLat), gap, LatLonField('Longitude', bLon)]),
        gap,
        SectionCard(title: 'Ship\'s position', children: [LatLonField('Latitude', sLat), gap, LatLonField('Longitude', sLon)]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    if (_all.any((x) => x.value == null)) return needs('Enter the two waypoints and the ship\'s position.');
    final r = crossTrack(latA: aLat.value!, lonA: aLon.value!, latB: bLat.value!, lonB: bLon.value!, lat: sLat.value!, lon: sLon.value!);
    final off = r.xtd.abs();
    return [
      SectionCard(children: [
        ResultHero(
          label: 'Off track',
          value: off.toStringAsFixed(2),
          unit: 'nm',
          caption: off < 0.005 ? 'On the track.' : '${(off * 10).toStringAsFixed(1)} cables to ${r.xtd > 0 ? 'starboard' : 'port'} of the track.',
        ),
      ]),
      gap,
      SectionCard(children: [
        BreakdownTable(initiallyOpen: true, rows: [
          BreakdownRow('Length of the leg', r.legDistance.toStringAsFixed(2), 'nm'),
          BreakdownRow('Made good along the track', r.alongFromA.toStringAsFixed(2), 'nm'),
          BreakdownRow('To go, from abeam to the waypoint', r.toGo.toStringAsFixed(2), 'nm'),
        ]),
      ]),
      gap,
      StatusChip(LbStatus.note('Measured from the great-circle line between the waypoints. On a short leg this is the same as the chart line${m.max(r.legDistance, 0) > 300 ? '; on this long leg a rhumb-line track on ECDIS will differ' : ''}.')),
    ];
  }
}
