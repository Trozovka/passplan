import 'dart:math' as m;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/components/components.dart';
import '../ui/nav_fields.dart';
import '../ui/theme/lb_theme.dart';
import '../ui/theme/tokens.dart';
import '../ui/tool_screen.dart';
import 'common.dart';

// ------------------------------------------------------------ noon report and voyage summary

class NoonReportTool extends ToolScreen {
  const NoonReportTool({super.key, super.store, super.useKeypad});
  @override
  State<NoonReportTool> createState() => NoonReportState();
}

class NoonReportState extends ToolState<NoonReportTool> {
  final prev = UtcInput(), now = UtcInput();
  final log = <Map<String, Object?>>[]; // saved days of this voyage
  @override
  String get title => 'Noon report and voyage summary';
  @override
  String get toolKey => 'noonreport';
  @override
  List<Listenable> get extraListenables => [prev.listenable, now.listenable];
  @override
  Map<String, Object?> saveExtra() => {'prev': prev.toJson(), 'now': now.toJson(), 'log': log};
  @override
  void loadExtra(Map<String, dynamic> j) {
    prev.load(j['prev']);
    now.load(j['now']);
    log
      ..clear()
      ..addAll([for (final x in (j['log'] as List? ?? const [])) Map<String, Object?>.from(x as Map)]);
  }

  @override
  void dispose() {
    prev.dispose();
    now.dispose();
    super.dispose();
  }

  NoonInput? get input {
    final a = prev.value, b = now.value, d = lbParse(tc('dist').text);
    if (a == null || b == null || d == null || !b.isAfter(a)) return null;
    return NoonInput(
      previous: a, now: b, distanceObserved: d, pitch: lbParse(tc('pitch').text), rpm: lbParse(tc('rpm').text),
      fuelUsed: lbParse(tc('fo').text) ?? 0, dieselUsed: lbParse(tc('do').text) ?? 0, distanceToGo: lbParse(tc('dtg').text) ?? 0,
    );
  }

  NoonInput _fromLog(Map<String, Object?> x) => NoonInput(
        previous: DateTime.parse(x['prev'] as String), now: DateTime.parse(x['now'] as String), distanceObserved: (x['dist'] as num).toDouble(),
        pitch: (x['pitch'] as num?)?.toDouble(), rpm: (x['rpm'] as num?)?.toDouble(), fuelUsed: (x['fo'] as num).toDouble(), dieselUsed: (x['do'] as num).toDouble(),
      );

  void addToLog() {
    final i = input;
    if (i == null) return;
    set(() {
      log.add({'prev': i.previous.toIso8601String(), 'now': i.now.toIso8601String(), 'dist': i.distanceObserved, 'pitch': i.pitch, 'rpm': i.rpm, 'fo': i.fuelUsed, 'do': i.dieselUsed});
      prev.value = i.now;
      now.value = i.now.add(const Duration(hours: 24));
      tc('dist').clear();
      tc('fo').clear();
      tc('do').clear();
    });
  }

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'This day', children: [
          UtcField('Previous noon', prev),
          gap,
          UtcField('This noon', now),
          const Padding(padding: EdgeInsets.only(top: 6), child: StatusChip(LbStatus.note('Enter both noons in UTC. A clock change then shows by itself as a 23 or 25 hour day.'))),
          gap,
          twoUp(NumberField(label: 'Distance run (observed)', unit: 'nm', controller: tc('dist')), NumberField(label: 'Distance to go', unit: 'nm', controller: tc('dtg'), required: false)),
          gap,
          twoUp(NumberField(label: 'Propeller pitch', unit: 'm', controller: tc('pitch'), required: false), NumberField(label: 'Average revolutions', unit: 'rpm', controller: tc('rpm'), required: false)),
          gap,
          twoUp(NumberField(label: 'Fuel oil used', unit: 'mt', controller: tc('fo'), required: false), NumberField(label: 'Diesel / gas oil used', unit: 'mt', controller: tc('do'), required: false)),
        ]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final i = input;
    final out = <Widget>[];
    if (i == null) {
      out.addAll(needs('Enter both noons and the distance run.'));
    } else {
      final r = noonReport(i);
      out.add(SectionCard(children: [
        ResultHero(label: 'Average speed', value: r.speed.toStringAsFixed(2), unit: 'kn', caption: 'Steaming time ${fmtHours(r.hours)}'),
        gap,
        BreakdownTable(initiallyOpen: true, title: 'This day', rows: [
          if (r.engineDistance != null) BreakdownRow('Engine distance', r.engineDistance!.toStringAsFixed(1), 'nm'),
          if (r.slipPercent != null) BreakdownRow('Slip', r.slipPercent!.toStringAsFixed(1), '%'),
          BreakdownRow('Fuel oil per day', r.fuelPerDay.toStringAsFixed(1), 'mt'),
          BreakdownRow('Diesel per day', r.dieselPerDay.toStringAsFixed(1), 'mt'),
          if (r.eta != null) BreakdownRow('ETA at this speed', fmtUtc(r.eta!).replaceAll(' UTC', ''), 'UTC'),
        ]),
        gap,
        FilledButton.icon(onPressed: addToLog, icon: const Icon(Icons.playlist_add), label: const Text('Add to the voyage log')),
      ]));
    }
    if (log.isNotEmpty) {
      final v = voyageSummary([for (final x in log) _fromLog(x)]);
      out.addAll([
        gap,
        SectionCard(title: 'Voyage so far (${log.length} days)', trailing: TextButton(onPressed: () => set(log.clear), child: const Text('New voyage')), children: [
          Text('${lbThousands(v.distance, 1)} nm in ${fmtHours(v.hours)}', style: lbNum(tt.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
          const SizedBox(height: 6),
          BreakdownTable(initiallyOpen: true, title: 'Totals', rows: [
            BreakdownRow('Average speed', v.speed.toStringAsFixed(2), 'kn'),
            if (v.slipPercent != null) BreakdownRow('Average slip', v.slipPercent!.toStringAsFixed(1), '%'),
            BreakdownRow('Fuel oil', v.fuel.toStringAsFixed(1), 'mt'),
            BreakdownRow('Diesel / gas oil', v.diesel.toStringAsFixed(1), 'mt'),
            BreakdownRow('Fuel per day', v.hours > 0 ? (v.fuel / v.hours * 24).toStringAsFixed(1) : '0', 'mt'),
          ]),
        ]),
      ]);
    }
    return out;
  }
}

// ------------------------------------------------------------ tidal stream

class TidalStreamTool extends ToolScreen {
  const TidalStreamTool({super.key, super.store, super.useKeypad});
  @override
  State<TidalStreamTool> createState() => TidalStreamState();
}

class TidalStreamState extends ToolState<TidalStreamTool> {
  @override
  String get title => 'Tidal stream rate';
  @override
  String get toolKey => 'stream';
  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'From the tidal diamond or atlas', children: [
          twoUp(NumberField(label: 'Spring rate', unit: 'kn', controller: tc('sr')), NumberField(label: 'Neap rate', unit: 'kn', controller: tc('nr'))),
          gap,
          NumberField(label: 'Direction (set)', unit: '°', controller: tc('dir'), required: false),
        ]),
        gap,
        SectionCard(title: 'Standard port, from the tide table', children: [
          twoUp(NumberField(label: 'Mean spring range', unit: 'm', controller: tc('msr')), NumberField(label: 'Mean neap range', unit: 'm', controller: tc('mnr'))),
          gap,
          twoUp(NumberField(label: 'Today\'s high water', unit: 'm', controller: tc('hw')), NumberField(label: 'Today\'s low water', unit: 'm', controller: tc('lw'), allowNegative: true)),
        ]),
      ];
  @override
  List<Widget> results(BuildContext context) {
    double? v(String k) => lbParse(tc(k).text);
    if (['sr', 'nr', 'msr', 'mnr', 'hw', 'lw'].any((k) => v(k) == null)) return needs('Enter the spring and neap rates and ranges, and today\'s high and low water.');
    if (v('msr') == v('mnr')) return needs('Spring and neap ranges cannot be the same.', error: true);
    final range = v('hw')! - v('lw')!;
    final rate = tidalStreamRate(springRate: v('sr')!, neapRate: v('nr')!, springRange: v('msr')!, neapRange: v('mnr')!, todayRange: range);
    final outside = range > v('msr')! || range < v('mnr')!;
    return [
      SectionCard(children: [
        ResultHero(label: 'Rate today', value: m.max(rate, 0).toStringAsFixed(1), unit: 'kn', caption: 'Range today ${range.toStringAsFixed(1)} m${v('dir') == null ? '' : ', set ${fmtBearing(v('dir')!)}'}'),
        if (outside) ...[gap, const StatusChip(LbStatus.check('Today\'s range is outside springs and neaps: the rate is extended beyond the table. Use with care.'))],
      ]),
    ];
  }
}

// ------------------------------------------------------------ horizon, lights, vertical angle

class HorizonTool extends ToolScreen {
  const HorizonTool({super.key, super.store, super.useKeypad});
  @override
  State<HorizonTool> createState() => HorizonState();
}

class HorizonState extends ToolState<HorizonTool> {
  @override
  String get title => 'Horizon, light range, distance off';
  @override
  String get toolKey => 'horizon';
  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'Horizon and rising / dipping distance of a light', children: [
          twoUp(NumberField(label: 'Height of eye', unit: 'm', controller: tc('eye')), NumberField(label: 'Height of the light', unit: 'm', controller: tc('light'), required: false)),
          gap,
          NumberField(label: 'Nominal (charted) range', unit: 'nm', controller: tc('nominal'), required: false),
        ]),
        gap,
        SectionCard(title: 'Distance off by vertical sextant angle', children: [
          twoUp(NumberField(label: 'Height of the object', unit: 'm', controller: tc('h'), required: false), NumberField(label: 'Angle (base to top)', unit: "'", controller: tc('ang'), required: false)),
        ]),
      ];
  @override
  List<Widget> results(BuildContext context) {
    double? v(String k) => lbParse(tc(k).text);
    final out = <Widget>[];
    if (v('eye') != null) {
      final cards = <Widget>[ResultHero(label: 'Distance to the horizon', value: horizonDistance(v('eye')!).toStringAsFixed(1), unit: 'nm', caption: 'Dip of the horizon ${dip(v('eye')!).toStringAsFixed(1)}\'')];
      if (v('light') != null) {
        final g = geographicRange(lightHeightM: v('light')!, eyeHeightM: v('eye')!);
        cards.addAll([gap, ResultHero(label: 'Geographic range of the light', value: g.toStringAsFixed(1), unit: 'nm')]);
        if (v('nominal') != null) {
          cards.addAll([gap, StatusChip(LbStatus.note('In clear weather the light is first seen at about ${m.min(g, v('nominal')!).toStringAsFixed(1)} nm (the lesser of the geographic and nominal ranges).'))]);
        }
      }
      out.add(SectionCard(children: cards));
    }
    if (v('h') != null && v('ang') != null && v('ang')! > 0) {
      if (out.isNotEmpty) out.add(gap);
      out.add(SectionCard(children: [ResultHero(label: 'Distance off', value: distanceByVerticalAngle(heightM: v('h')!, angleMin: v('ang')!).toStringAsFixed(2), unit: 'nm', caption: 'Object within the horizon; height above the waterline')]));
    }
    return out.isEmpty ? needs('Enter the height of eye, or an object\'s height and angle.') : out;
  }
}

// ------------------------------------------------------------ dew point, interpolation, zone time

class WeatherSumsTool extends ToolScreen {
  const WeatherSumsTool({super.key, super.store, super.useKeypad});
  @override
  State<WeatherSumsTool> createState() => WeatherSumsState();
}

class WeatherSumsState extends ToolState<WeatherSumsTool> {
  @override
  String get title => 'Dew point, interpolation, zone time';
  @override
  String get toolKey => 'sums';
  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'Dew point (cargo ventilation)', children: [
          twoUp(NumberField(label: 'Outside dry bulb', unit: '°C', controller: tc('od'), allowNegative: true, required: false), NumberField(label: 'Outside wet bulb', unit: '°C', controller: tc('ow'), allowNegative: true, required: false)),
          gap,
          twoUp(NumberField(label: 'Hold dry bulb', unit: '°C', controller: tc('hd'), allowNegative: true, required: false), NumberField(label: 'Hold wet bulb', unit: '°C', controller: tc('hw'), allowNegative: true, required: false)),
        ]),
        gap,
        SectionCard(title: 'Interpolation', children: [
          twoUp(NumberField(label: 'x1', unit: '', controller: tc('x1'), allowNegative: true, required: false), NumberField(label: 'y1', unit: '', controller: tc('y1'), allowNegative: true, required: false)),
          gap,
          twoUp(NumberField(label: 'x2', unit: '', controller: tc('x2'), allowNegative: true, required: false), NumberField(label: 'y2', unit: '', controller: tc('y2'), allowNegative: true, required: false)),
          gap,
          NumberField(label: 'Find y for x =', unit: '', controller: tc('x'), allowNegative: true, required: false),
        ]),
        gap,
        SectionCard(title: 'Zone time', children: [
          twoUp(NumberField(label: 'Longitude', unit: '°', controller: tc('zlon'), required: false), NumberField(label: 'East = 1, West = -1', unit: '', controller: tc('zew', '1'), allowNegative: true, required: false)),
        ]),
      ];
  @override
  List<Widget> results(BuildContext context) {
    double? v(String k) => lbParse(tc(k).text);
    final out = <Widget>[];
    double? dp(String d, String w) => v(d) == null || v(w) == null || v(w)! > v(d)! ? null : dewPoint(tempC: v(d)!, humidityPercent: humidityFromWetBulb(dryC: v(d)!, wetC: v(w)!).clamp(1, 100));
    final o = dp('od', 'ow'), h = dp('hd', 'hw');
    if (o != null) {
      out.add(SectionCard(children: [
        ResultHero(label: 'Outside dew point', value: o.toStringAsFixed(1), unit: '°C'),
        if (h != null) ...[
          gap,
          ResultHero(label: 'Hold dew point', value: h.toStringAsFixed(1), unit: '°C'),
          gap,
          StatusChip(o < h
              ? const LbStatus.ok('Outside dew point is lower than the hold\'s: ventilate.')
              : const LbStatus.check('Outside dew point is not lower than the hold\'s: do not ventilate (ship\'s sweat risk).')),
        ],
      ]));
    }
    if (['x1', 'y1', 'x2', 'y2', 'x'].every((k) => v(k) != null) && v('x1') != v('x2')) {
      if (out.isNotEmpty) out.add(gap);
      out.add(SectionCard(children: [ResultHero(label: 'Interpolated y', value: interpolate(v('x')!, v('x1')!, v('y1')!, v('x2')!, v('y2')!).toStringAsFixed(4), unit: '')]));
    }
    if (v('zlon') != null && v('zlon')! <= 180) {
      final zd = zoneDescription(v('zlon')! * ((v('zew') ?? 1) < 0 ? -1 : 1));
      if (out.isNotEmpty) out.add(gap);
      out.add(SectionCard(children: [
        ResultHero(label: 'Zone description', value: '${zd >= 0 ? '+' : ''}$zd', unit: 'h', caption: 'Zone time ${zd >= 0 ? '+' : '-'} ${zd.abs()} h = UTC.  Ship\'s clocks UTC${-zd >= 0 ? '+' : ''}${-zd}.'),
      ]));
    }
    return out.isEmpty ? needs('Fill any of the three sections.') : out;
  }
}

// ------------------------------------------------------------ deviation card

class DeviationTool extends ToolScreen {
  const DeviationTool({super.key, super.store, super.useKeypad});
  @override
  State<DeviationTool> createState() => DeviationState();
}

class DeviationState extends ToolState<DeviationTool> {
  static const heads = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  @override
  String get title => 'Deviation card';
  @override
  String get toolKey => 'deviation';
  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'Deviation observed on each heading', children: [
          Text('East is plus, West is minus. From a swing, or from compass errors by azimuth with the variation taken off.', style: Theme.of(context).textTheme.bodySmall),
          gap,
          for (var i = 0; i < 8; i += 2) ...[
            twoUp(
              NumberField(label: 'Heading ${heads[i]}', unit: '°', controller: tc('d$i'), allowNegative: true),
              NumberField(label: 'Heading ${heads[i + 1]}', unit: '°', controller: tc('d${i + 1}'), allowNegative: true),
            ),
            gap,
          ],
        ]),
      ];
  @override
  List<Widget> results(BuildContext context) {
    final d = [for (var i = 0; i < 8; i++) lbParse(tc('d$i').text)];
    if (d.contains(null)) return needs('Enter the deviation on all eight headings.');
    final k = deviationCoefficients([for (final x in d) x!]);
    final c = context.lb.c;
    String ew(double v) => '${v.abs().toStringAsFixed(1)}° ${v >= 0 ? 'E' : 'W'}';
    final worst = [for (var h = 0; h < 360; h += 5) deviationOn(h.toDouble(), k).abs()].reduce(m.max);
    return [
      SectionCard(children: [
        ResultHero(label: 'Largest deviation', value: worst.toStringAsFixed(1), unit: '°', status: worst > 5 ? const LbStatus.check('More than 5°: the compass should be adjusted.') : const LbStatus.ok('Within 5°.')),
        gap,
        AspectRatio(aspectRatio: 1.6, child: CustomPaint(painter: _DevPainter(k, [for (final x in d) x!], c.border, c.textSecondary, c.accent, c.brass))),
      ]),
      gap,
      SectionCard(children: [
        BreakdownTable(initiallyOpen: true, title: 'Coefficients and deviation card', rows: [
          BreakdownRow('A (constant)', k.a.toStringAsFixed(2), '°'),
          BreakdownRow('B (fore-and-aft)', k.b.toStringAsFixed(2), '°'),
          BreakdownRow('C (athwartships)', k.c.toStringAsFixed(2), '°'),
          BreakdownRow('D (quadrantal)', k.d.toStringAsFixed(2), '°'),
          BreakdownRow('E', k.e.toStringAsFixed(2), '°'),
          const BreakdownRow.heading('Deviation every 20°'),
          for (var h = 0; h < 360; h += 20) BreakdownRow('Heading ${h.toString().padLeft(3, '0')}°', ew(deviationOn(h.toDouble(), k)), ''),
        ]),
      ]),
    ];
  }
}

class _DevPainter extends CustomPainter {
  final ({double a, double b, double c, double d, double e}) k;
  final List<double> obs;
  final Color grid, muted, line, mark;
  _DevPainter(this.k, this.obs, this.grid, this.muted, this.line, this.mark);
  @override
  void paint(Canvas canvas, Size size) {
    final big = m.max(3.0, [for (var h = 0; h < 360; h += 5) deviationOn(h.toDouble(), k).abs()].reduce(m.max) * 1.2);
    double x(double h) => 24 + (size.width - 30) * h / 360;
    double y(double v) => size.height / 2 - v / big * (size.height / 2 - 14);
    final gp = Paint()..color = grid;
    canvas.drawLine(Offset(x(0), y(0)), Offset(x(360), y(0)), gp);
    for (var h = 0; h <= 360; h += 90) {
      canvas.drawLine(Offset(x(h.toDouble()), 8), Offset(x(h.toDouble()), size.height - 8), gp);
      final tp = TextPainter(text: TextSpan(text: '${h.toString().padLeft(3, '0')}°', style: TextStyle(color: muted, fontSize: 13, fontFamily: Lb.fontSans)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(x(h.toDouble()) + 3, size.height - 18));
    }
    for (final (t, v) in [('E', big * 0.8), ('W', -big * 0.8)]) {
      final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(color: muted, fontSize: 13, fontFamily: Lb.fontSans)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(4, y(v) - 8));
    }
    final path = Path()..moveTo(x(0), y(deviationOn(0, k)));
    for (var h = 2; h <= 360; h += 2) {
      path.lineTo(x(h.toDouble()), y(deviationOn(h.toDouble(), k)));
    }
    canvas.drawPath(path, Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5);
    for (var i = 0; i < 8; i++) {
      canvas.drawCircle(Offset(x(i * 45.0), y(obs[i])), 5, Paint()..color = mark);
    }
  }

  @override
  bool shouldRepaint(_DevPainter o) => true;
}

// ------------------------------------------------------------ harmonic tide prediction

class HarmonicTideTool extends ToolScreen {
  const HarmonicTideTool({super.key, super.store, super.useKeypad});
  @override
  State<HarmonicTideTool> createState() => HarmonicTideState();
}

class HarmonicTideState extends ToolState<HarmonicTideTool> {
  @override
  String get title => 'Tide by harmonic constants';
  @override
  String get toolKey => 'harmonic';
  @override
  List<List<Object>>? get guide => const [
        ['Open the tide tables at Part III and copy the port\'s constants: mean level, then g and H for M2, S2, K1 and O1, and the shallow water corrections if the port has them.'],
        ['From the daily table copy the angles A and factors F for your date. The next day\'s line is optional and makes the curve follow the tables more closely.'],
        ['Type the hour you want. The curve of the day and the high and low waters are worked out.'],
      ];
  @override
  String? get guideNote => 'Times are in the time zone of the tide tables. Heights are above chart datum.';
  static const cons = ['M2', 'S2', 'K1', 'O1'];

  double? v(String k) => lbParse(tc(k).text);

  HarmonicPort? get port {
    if (v('ml') == null || cons.any((c) => v('g$c') == null || v('h$c') == null)) return null;
    return HarmonicPort(
      meanLevel: v('ml')!, seasonal: v('sc') ?? 0, gM2: v('gM2')!, hM2: v('hM2')!, gS2: v('gS2')!, hS2: v('hS2')!, gK1: v('gK1')!, hK1: v('hK1')!, gO1: v('gO1')!, hO1: v('hO1')!,
      f4: v('f4') ?? 0, bigF4: v('F4') ?? 0, f6: v('f6') ?? 0, bigF6: v('F6') ?? 0,
    );
  }

  TidalDay? _day(String p) {
    if (cons.any((c) => v('$p${c}a') == null || v('$p${c}f') == null)) return null;
    return TidalDay(aM2: v('${p}M2a')!, fM2: v('${p}M2f')!, aS2: v('${p}S2a')!, fS2: v('${p}S2f')!, aK1: v('${p}K1a')!, fK1: v('${p}K1f')!, aO1: v('${p}O1a')!, fO1: v('${p}O1f')!);
  }

  @override
  List<Widget> inputs(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    Widget four(String title, String note, Widget Function(String c) row) => SectionCard(title: title, children: [
          Text(note, style: tt.bodySmall),
          for (final c in cons) ...[gap, row(c)],
        ]);
    return [
      SectionCard(title: 'Port', children: [
        Text('From the tide tables, Part III (harmonic constants) for the port.', style: tt.bodySmall),
        gap,
        twoUp(NumberField(label: 'Mean level ML (Z0)', unit: 'm', controller: tc('ml')), NumberField(label: 'Seasonal change', unit: 'm', controller: tc('sc', '0'), allowNegative: true, required: false)),
      ]),
      gap,
      four('Constituents', 'g in degrees, H in metres.', (c) => twoUp(NumberField(label: '$c  g', unit: '°', controller: tc('g$c')), NumberField(label: '$c  H', unit: 'm', controller: tc('h$c')))),
      gap,
      SectionCard(title: 'Shallow water corrections (if given)', children: [
        twoUp(NumberField(label: 'f4', unit: '°', controller: tc('f4'), required: false), NumberField(label: 'F4', unit: '', controller: tc('F4'), required: false)),
        gap,
        twoUp(NumberField(label: 'f6', unit: '°', controller: tc('f6'), required: false), NumberField(label: 'F6', unit: '', controller: tc('F6'), required: false)),
      ]),
      gap,
      four('The day', 'Tidal angles A and factors F for the date, from the daily table.', (c) => twoUp(NumberField(label: '$c  A', unit: '°', controller: tc('d${c}a')), NumberField(label: '$c  F', unit: '', controller: tc('d${c}f')))),
      gap,
      four('The next day (optional)', 'With the next day\'s A and F the curve follows the tables through the day.', (c) => twoUp(NumberField(label: '$c  A', unit: '°', controller: tc('n${c}a'), required: false), NumberField(label: '$c  F', unit: '', controller: tc('n${c}f'), required: false))),
      gap,
      SectionCard(title: 'Height at a time', children: [
        twoUp(NumberField(label: 'Hour', unit: 'h', controller: tc('hh', '12'), required: false), NumberField(label: 'Minute', unit: 'min', controller: tc('mm', '0'), required: false)),
        const Padding(padding: EdgeInsets.only(top: 6), child: StatusChip(LbStatus.note('Times are in the time zone of the tide tables for that port. Heights are in metres above chart datum. g in degrees and H in metres, exactly as printed in Part III; do not mix tables of different years.'))),
      ]),
    ];
  }

  String _hm(double hours) {
    final mins = (hours * 60).round().clamp(0, 1439);
    return '${two(mins ~/ 60)}${two(mins % 60)}';
  }

  @override
  List<Widget> results(BuildContext context) {
    final p = port, d = _day('d'), n = _day('n');
    if (p == null || d == null) return needs('Enter the port\'s constants and the day\'s angles and factors.');
    final turns = harmonicTurns(p, d, next: n);
    final t = (v('hh') ?? 12) + (v('mm') ?? 0) / 60;
    final c = context.lb.c;
    return [
      SectionCard(children: [
        if (t >= 0 && t < 24) ResultHero(label: 'Height at ${_hm(t)}', value: harmonicHeight(p, d, t, next: n).toStringAsFixed(2), unit: 'm'),
        gap,
        AspectRatio(aspectRatio: 1.7, child: CustomPaint(painter: _TidePainter((x) => harmonicHeight(p, d, x, next: n), turns, t, c.border, c.textSecondary, c.accent, c.brass))),
      ]),
      gap,
      SectionCard(children: [
        BreakdownTable(initiallyOpen: true, title: 'High and low waters', rows: [
          for (final x in turns) BreakdownRow('${x.high ? 'High water' : 'Low water'}  ${_hm(x.hours)}', x.height.toStringAsFixed(2), 'm', strong: x.high),
        ]),
      ]),
      gap,
      const StatusChip(LbStatus.note('Admiralty simplified harmonic method (NP 159): four constituents and the shallow water corrections. Good for most ports; where the tide tables print predictions, those come first.')),
    ];
  }
}

class _TidePainter extends CustomPainter {
  final double Function(double) h;
  final List<TideTurn> turns;
  final double at;
  final Color grid, muted, line, mark;
  _TidePainter(this.h, this.turns, this.at, this.grid, this.muted, this.line, this.mark);
  @override
  void paint(Canvas canvas, Size size) {
    final ys = [for (var t = 0.0; t <= 24; t += 0.25) h(t)];
    final lo = ys.reduce(m.min) - 0.2, hi = ys.reduce(m.max) + 0.2;
    double x(double t) => 34 + (size.width - 42) * t / 24;
    double y(double v) => size.height - 20 - (v - lo) / (hi - lo) * (size.height - 30);
    void text(String s, Offset o) {
      final tp = TextPainter(text: TextSpan(text: s, style: TextStyle(color: muted, fontSize: 13, fontFamily: Lb.fontSans)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, o);
    }

    final gp = Paint()..color = grid;
    for (var t = 0; t <= 24; t += 6) {
      canvas.drawLine(Offset(x(t.toDouble()), 6), Offset(x(t.toDouble()), size.height - 20), gp);
      text(t.toString().padLeft(2, '0'), Offset(x(t.toDouble()) - 8, size.height - 18));
    }
    for (var v = lo.ceil(); v <= hi.floor(); v++) {
      canvas.drawLine(Offset(34, y(v.toDouble())), Offset(size.width - 8, y(v.toDouble())), gp);
      text('$v m', Offset(2, y(v.toDouble()) - 8));
    }
    final path = Path()..moveTo(x(0), y(ys.first));
    for (var i = 1; i < ys.length; i++) {
      path.lineTo(x(i * 0.25), y(ys[i]));
    }
    canvas.drawPath(path, Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5);
    for (final t in turns) {
      canvas.drawCircle(Offset(x(t.hours), y(t.height)), 4, Paint()..color = line);
    }
    if (at >= 0 && at <= 24) canvas.drawCircle(Offset(x(at), y(h(at))), 7, Paint()..color = mark);
  }

  @override
  bool shouldRepaint(_TidePainter o) => true;
}
