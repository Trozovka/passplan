import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/components/components.dart';
import '../ui/nav_fields.dart';
import '../ui/theme/lb_theme.dart';
import '../ui/theme/tokens.dart';
import '../ui/tool_screen.dart';
import 'common.dart';
import 'plots.dart';

// ------------------------------------------------------------ bodies

const planetNames = ['Sun', 'Moon', 'Venus', 'Mars', 'Jupiter', 'Saturn'];
final bodyNames = [...planetNames, for (final s in navStars) s.name];

Body? planetOf(String n) => switch (n) { 'Sun' => Body.sun, 'Venus' => Body.venus, 'Mars' => Body.mars, 'Jupiter' => Body.jupiter, 'Saturn' => Body.saturn, _ => null };

Apparent placeOf(String name, DateTime utc) {
  if (name == 'Moon') return moon(utc);
  final b = planetOf(name);
  return b != null ? body(b, utc) : starPlace(starByName(name)!, utc);
}

/// Sun and Moon are taken by a limb.
bool hasLimb(String name) => name == 'Sun' || name == 'Moon';

class BodyPicker extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final bool sunAndPlanetsOnly;
  const BodyPicker({super.key, required this.value, required this.onChanged, this.sunAndPlanetsOnly = false});
  @override
  Widget build(BuildContext context) {
    final lb = context.lb;
    final tt = Theme.of(context).textTheme;
    final list = sunAndPlanetsOnly ? planetNames : bodyNames;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('Body', style: tt.labelMedium?.copyWith(color: lb.c.textSecondary)),
      const SizedBox(height: 6),
      DropdownButtonFormField<String>(
        initialValue: list.contains(value) ? value : list.first,
        isExpanded: true,
        style: tt.bodyLarge,
        items: [for (final n in list) DropdownMenuItem(value: n, child: Text(n))],
        onChanged: (v) => onChanged(v ?? list.first),
      ),
    ]);
  }
}

/// Sextant altitude as degrees and minutes.
class HsField extends StatelessWidget {
  final String label;
  final TextEditingController deg, min;
  const HsField(this.label, this.deg, this.min, {super.key});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: Lb.s1),
        twoUp(NumberField(label: 'Degrees', unit: '°', controller: deg), NumberField(label: 'Minutes', unit: "'", controller: min, required: false)),
      ]);
}

double? hsOf(TextEditingController d, TextEditingController m) {
  final a = lbParse(d.text), b = lbParse(m.text.isEmpty ? '0' : m.text);
  if (a == null || b == null || b >= 60 || b < 0) return null;
  return a + b / 60;
}

Widget limbPicker(Limb value, ValueChanged<Limb> on) => SegmentedButton<Limb>(
      showSelectedIcon: false,
      segments: const [ButtonSegment(value: Limb.lower, label: Text('Lower limb')), ButtonSegment(value: Limb.upper, label: Text('Upper limb'))],
      selected: {value},
      onSelectionChanged: (v) => on(v.first),
    );

/// Height of eye, index error, temperature, pressure: one card shared by sight tools.
List<Widget> instrumentCard(TextEditingController eye, TextEditingController ie, TextEditingController temp, TextEditingController press) => [
      SectionCard(title: 'Sextant and conditions', children: [
        twoUp(
          NumberField(label: 'Height of eye', unit: 'm', controller: eye),
          NumberField(label: 'Index error', unit: "'", controller: ie, allowNegative: true, required: false, hint: '+ on the arc (subtracted)'),
        ),
        gap,
        twoUp(
          NumberField(label: 'Air temperature', unit: '°C', controller: temp, allowNegative: true, required: false),
          NumberField(label: 'Pressure', unit: 'hPa', controller: press, required: false),
        ),
      ]),
    ];

AltitudeCorrection? correct({required String bodyName, required DateTime utc, required double hs, required double eye, double ie = 0, double temp = 10, double press = 1010, Limb limb = Limb.lower}) {
  final a = placeOf(bodyName, utc);
  final isStar = starByName(bodyName) != null;
  return correctAltitude(
    hs: hs,
    heightOfEyeM: eye,
    indexError: ie,
    semiDiameterMin: hasLimb(bodyName) ? a.semiDiameter : 0,
    horizontalParallaxMin: isStar ? 0 : a.horizontalParallax,
    limb: hasLimb(bodyName) ? limb : Limb.centre,
    tempC: temp,
    pressureHpa: press,
  );
}

// ------------------------------------------------------------ almanac

class AlmanacTool extends ToolScreen {
  const AlmanacTool({super.key, super.store, super.useKeypad});
  @override
  State<AlmanacTool> createState() => AlmanacState();
}

class AlmanacState extends ToolState<AlmanacTool> {
  String bodyName = 'Sun';
  final time = UtcInput();
  final lon = LatLonInput(false);
  @override
  String get title => 'Almanac';
  @override
  String get toolKey => 'almanac';
  @override
  List<Listenable> get extraListenables => [time.listenable, lon.listenable];
  @override
  Map<String, Object?> saveExtra() => {'body': bodyName, 'lon': lon.toJson()};
  @override
  void loadExtra(Map<String, dynamic> j) {
    bodyName = (j['body'] as String?) ?? 'Sun';
    lon.load(j['lon']);
  }

  @override
  void dispose() {
    time.dispose();
    lon.dispose();
    super.dispose();
  }

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(children: [
          BodyPicker(value: bodyName, onChanged: (v) => set(() => bodyName = v)),
          gap,
          UtcField('Time', time),
        ]),
        gap,
        SectionCard(title: 'Longitude (optional, for LHA)', children: [LatLonField('Longitude', lon)]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    final t = time.value;
    if (t == null) return needs('Enter a valid time.');
    final a = placeOf(bodyName, t);
    final star = starByName(bodyName) != null;
    final lo = lon.value;
    return [
      SectionCard(children: [
        ResultHero(label: 'GHA $bodyName', value: fmtDegMin(a.gha), unit: ''),
        gap,
        ResultHero(label: 'Declination', value: fmtLat(a.dec), unit: ''),
        if (lo != null) ...[gap, Text('LHA ${fmtDegMin(norm360(a.gha + lo))}')],
      ]),
      gap,
      SectionCard(children: [
        BreakdownTable(initiallyOpen: true, title: 'Almanac values', rows: [
          BreakdownRow('GHA Aries', fmtDegMin(ghaAries(t)), ''),
          if (star) BreakdownRow('SHA', fmtDegMin(a.sha), ''),
          if (!star) BreakdownRow('Semi-diameter', a.semiDiameter.toStringAsFixed(1), "'"),
          if (!star) BreakdownRow('Horizontal parallax', a.horizontalParallax.toStringAsFixed(1), "'"),
          if (!star) BreakdownRow('Distance', a.distance.toStringAsFixed(4), 'au'),
          BreakdownRow('Time', fmtUtc(t), ''),
        ]),
      ]),
      if ((t.year - DateTime.now().year).abs() > 30) ...[
        gap,
        const StatusChip(LbStatus.check('This date is more than 30 years from today. The Earth-rotation correction (Delta T) is only known well for some decades ahead, so GHA here may be out by more than 0.1\'. Declination is not affected.')),
      ],
    ];
  }
}

// ------------------------------------------------------------ sight reduction and fix

class SightEntry {
  String body = 'Sun';
  Limb limb = Limb.lower;
  final time = UtcInput();
  final deg = TextEditingController(), min = TextEditingController();
  Map<String, Object?> toJson() => {'b': body, 'l': limb.name, 't': time.toJson(), 'd': deg.text, 'm': min.text};
  void load(Map j) {
    body = (j['b'] as String?) ?? 'Sun';
    limb = Limb.values.asNameMap()[j['l']] ?? Limb.lower;
    time.load(j['t']);
    deg.text = (j['d'] as String?) ?? '';
    min.text = (j['m'] as String?) ?? '';
  }

  Listenable get listenable => Listenable.merge([time.listenable, deg, min]);
  void dispose() {
    time.dispose();
    deg.dispose();
    min.dispose();
  }
}

class SightTool extends ToolScreen {
  const SightTool({super.key, super.store, super.useKeypad});
  @override
  State<SightTool> createState() => SightState();
}

class SightState extends ToolState<SightTool> {
  final lat = LatLonInput(true), lon = LatLonInput(false);
  final sights = <SightEntry>[SightEntry()];
  @override
  String get title => 'Sight reduction and fix';
  @override
  String get toolKey => 'sight';
  @override
  List<List<Object>>? get guide => const [
        ['Type the DR position for the time of the fix.'],
        ['For each sight: choose the body, then the time (always UTC), the sextant altitude, index error and height of eye. ', Icons.add, 'Add sight for the next one.'],
        ['One sight gives a position line. Two or more give a fix. For sights taken at different times, give the course and speed: the earlier lines are run on.'],
        ['The result shows the intercept and azimuth of each sight, the plot and the fix.'],
      ];
  @override
  List<Listenable> get extraListenables => [lat.listenable, lon.listenable];
  @override
  Map<String, Object?> saveExtra() => {'lat': lat.toJson(), 'lon': lon.toJson(), 'sights': [for (final s in sights) s.toJson()]};
  @override
  void loadExtra(Map<String, dynamic> j) {
    lat.load(j['lat']);
    lon.load(j['lon']);
    final l = (j['sights'] as List?) ?? const [];
    if (l.isNotEmpty) {
      for (final s in sights) {
        s.dispose();
      }
      sights
        ..clear()
        ..addAll([for (final x in l) SightEntry()..load(x as Map)]);
    }
    for (final s in sights) {
      s.listenable.addListener(changed);
    }
  }

  @override
  void initState() {
    super.initState();
    for (final s in sights) {
      s.listenable.addListener(changed);
    }
  }

  @override
  void dispose() {
    lat.dispose();
    lon.dispose();
    for (final s in sights) {
      s.dispose();
    }
    super.dispose();
  }

  void addSight() => set(() {
        final s = SightEntry();
        if (sights.isNotEmpty) s.time.value = sights.last.time.value;
        s.listenable.addListener(changed);
        sights.add(s);
      });

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'DR position', children: [
          LatLonField('Latitude', lat),
          gap,
          LatLonField('Longitude', lon),
          gap,
          twoUp(
            NumberField(label: 'Course (for running fix)', unit: '°', controller: tc('course'), required: false),
            NumberField(label: 'Speed', unit: 'kn', controller: tc('speed'), required: false),
          ),
        ]),
        gap,
        ...instrumentCard(tc('eye', '20'), tc('ie', '0'), tc('temp', '10'), tc('press', '1010')),
        gap,
        for (final (i, s) in sights.indexed) ...[
          SectionCard(
            title: 'Sight ${i + 1}',
            trailing: sights.length > 1
                ? IconButton(
                    tooltip: 'Remove this sight (Undo brings it back)',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () {
                      final gone = sights[i];
                      set(() => sights.removeAt(i));
                      undoToast(context, 'Sight ${i + 1} removed.', () => set(() => sights.insert(i.clamp(0, sights.length), gone)));
                    },
                  )
                : null,
            children: [
              BodyPicker(value: s.body, onChanged: (v) => set(() => s.body = v)),
              if (hasLimb(s.body)) ...[gap, Align(alignment: Alignment.centerLeft, child: limbPicker(s.limb, (v) => set(() => s.limb = v)))],
              gap,
              HsField('Sextant altitude', s.deg, s.min),
              gap,
              UtcField('Time of sight', s.time),
            ],
          ),
          gap,
        ],
        Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(onPressed: addSight, icon: const Icon(Icons.add), label: const Text('Add sight'))),
      ];

  @override
  List<Widget> results(BuildContext context) {
    final la = lat.value, lo = lon.value;
    final eye = lbParse(tc('eye').text);
    if (la == null || lo == null || eye == null) return needs('Enter the DR position and the height of eye.');
    final ie = lbParse(tc('ie').text) ?? 0, temp = lbParse(tc('temp').text) ?? 10, press = lbParse(tc('press').text) ?? 1010;
    final course = lbParse(tc('course').text), speed = lbParse(tc('speed').text);
    final ap = Position(la, lo);
    final rows = <BreakdownRow>[];
    final lops = <Lop>[];
    final times = <DateTime>[];
    final plotNames = <String>[];
    var plotLops = <Lop>[];
    Position? plotFix;
    for (final (i, s) in sights.indexed) {
      final hs = hsOf(s.deg, s.min), t = s.time.value;
      if (hs == null || t == null) continue;
      final c = correct(bodyName: s.body, utc: t, hs: hs, eye: eye, ie: ie, temp: temp, press: press, limb: s.limb)!;
      final a = placeOf(s.body, t);
      final r = reduce(ap: ap, gha: a.gha, dec: a.dec);
      final lop = Lop(ap, r.zn, (c.ho - r.hc) * 60);
      lops.add(lop);
      times.add(t);
      plotNames.add(s.body);
      rows.addAll([
        BreakdownRow.heading('Sight ${i + 1}: ${s.body}, ${fmtUtc(t)}'),
        BreakdownRow('Dip', '-${c.dipMin.toStringAsFixed(1)}', "'"),
        BreakdownRow('Refraction', '-${c.refractionMin.toStringAsFixed(1)}', "'"),
        if (c.semiDiameterMin != 0) BreakdownRow('Semi-diameter', c.semiDiameterMin.toStringAsFixed(1), "'"),
        if (c.parallaxMin != 0) BreakdownRow('Parallax', '+${c.parallaxMin.toStringAsFixed(1)}', "'"),
        BreakdownRow('Observed altitude Ho', fmtDegMin(c.ho), ''),
        BreakdownRow('GHA / Dec', '${fmtDegMin(a.gha)} / ${fmtLat(a.dec)}', ''),
        BreakdownRow('Computed altitude Hc', fmtDegMin(r.hc), ''),
        BreakdownRow('Azimuth Zn', fmtBearing(r.zn), ''),
        BreakdownRow('Intercept', '${lop.intercept.abs().toStringAsFixed(1)} ${lop.intercept >= 0 ? 'towards' : 'away'}', 'nm', strong: true),
      ]);
    }
    if (lops.isEmpty) return needs('Enter at least one sight (altitude and time).');
    Widget hero;
    if (lops.length >= 2) {
      // advance all lines to the time of the last sight (running fix)
      final last = times.reduce((a, b) => a.isAfter(b) ? a : b);
      final adv = [
        for (final (i, l) in lops.indexed)
          (course != null && speed != null) ? advanceLop(l, course, speed * last.difference(times[i]).inSeconds / 3600) : l,
      ];
      plotLops = adv;
      try {
        final f = fixFromLops(adv);
        plotFix = f.fix;
        hero = SectionCard(children: [
          ResultHero(label: 'Fix at ${fmtUtc(last)}', value: fmtLat(f.fix.lat), unit: ''),
          Text(fmtLon(f.fix.lon), style: Theme.of(context).textTheme.displaySmall?.copyWith(fontSize: context.lb.sizes.input)),
          gap,
          StatusChip(f.spreadNm < 1.5
              ? LbStatus.ok('Lines agree within ${f.spreadNm.toStringAsFixed(1)} nm.')
              : LbStatus.check('Lines spread ${f.spreadNm.toStringAsFixed(1)} nm. Check a sight or the times.')),
          if (course == null || speed == null)
            const Padding(padding: EdgeInsets.only(top: 8), child: StatusChip(LbStatus.note('No course and speed: sights treated as simultaneous.'))),
        ]);
      } on ArgumentError catch (e) {
        hero = SectionCard(children: [StatusChip(LbStatus.check('${e.message} Choose bodies further apart in azimuth.'))]);
      }
    } else {
      final l = lops.first;
      plotLops = lops;
      hero = SectionCard(children: [
        ResultHero(label: 'Intercept', value: l.intercept.abs().toStringAsFixed(1), unit: l.intercept >= 0 ? 'nm towards' : 'nm away', caption: 'Azimuth ${fmtBearing(l.zn)} from the DR'),
        gap,
        const StatusChip(LbStatus.note('Add a second sight for a fix.')),
      ]);
    }
    return [
      hero,
      gap,
      SectionCard(title: 'Plot', children: [
        AspectRatio(aspectRatio: 1.2, child: SightPlot(lops: plotLops, fix: plotFix, names: plotNames)),
        const SizedBox(height: 6),
        Text('DR at the centre; each line of position is drawn at right angles to its azimuth. Rings every ${plotRing(plotLops).toStringAsFixed(0)} nm.', style: Theme.of(context).textTheme.bodySmall),
      ]),
      gap,
      SectionCard(children: [BreakdownTable(rows: rows)]),
    ];
  }
}

// ------------------------------------------------------------ noon latitude

class NoonTool extends ToolScreen {
  const NoonTool({super.key, super.store, super.useKeypad});
  @override
  State<NoonTool> createState() => NoonState();
}

class NoonState extends ToolState<NoonTool> {
  final lon = LatLonInput(false);
  final day = UtcInput();
  Limb limb = Limb.lower;
  bool south = true;
  @override
  String get title => 'Noon latitude';
  @override
  String get toolKey => 'noon';
  @override
  List<Listenable> get extraListenables => [lon.listenable, day.listenable];
  @override
  Map<String, Object?> saveExtra() => {'lon': lon.toJson(), 'limb': limb.name, 'south': south};
  @override
  void loadExtra(Map<String, dynamic> j) {
    lon.load(j['lon']);
    limb = Limb.values.asNameMap()[j['limb']] ?? Limb.lower;
    south = j['south'] != false;
  }

  @override
  void dispose() {
    lon.dispose();
    day.dispose();
    super.dispose();
  }

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(children: [
          UtcField('Date (any time that day)', day),
          gap,
          LatLonField('DR longitude', lon),
        ]),
        gap,
        ...instrumentCard(tc('eye', '20'), tc('ie', '0'), tc('temp', '10'), tc('press', '1010')),
        gap,
        SectionCard(title: 'Meridian altitude of the Sun', children: [
          Align(alignment: Alignment.centerLeft, child: limbPicker(limb, (v) => set(() => limb = v))),
          gap,
          HsField('Sextant altitude (highest)', tc('d'), tc('m')),
          gap,
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: true, label: Text('Sun bears South')), ButtonSegment(value: false, label: Text('Sun bears North'))],
            selected: {south},
            onSelectionChanged: (v) => set(() => south = v.first),
          ),
        ]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    final lo = lon.value, d = day.value, eye = lbParse(tc('eye').text), hs = hsOf(tc('d'), tc('m'));
    if (lo == null || d == null) return needs('Enter the date and the DR longitude.');
    final lan = meridianPassage(day: d, lon: lo);
    final out = [
      SectionCard(children: [ResultHero(label: 'Local apparent noon', value: fmtUtc(lan).replaceAll(' UTC', ''), unit: 'UTC')]),
    ];
    if (hs == null || eye == null) return [...out, gap, ...needs('Enter the sextant altitude and height of eye for the latitude.')];
    final c = correct(bodyName: 'Sun', utc: lan, hs: hs, eye: eye, ie: lbParse(tc('ie').text) ?? 0, temp: lbParse(tc('temp').text) ?? 10, press: lbParse(tc('press').text) ?? 1010, limb: limb)!;
    final sun = body(Body.sun, lan);
    final lat = latitudeByMeridian(ho: c.ho, dec: sun.dec, bodyBearsSouth: south);
    return [
      ...out,
      gap,
      SectionCard(children: [ResultHero(label: 'Latitude', value: fmtLat(lat), unit: '')]),
      gap,
      SectionCard(children: [
        BreakdownTable(rows: [
          BreakdownRow('Observed altitude Ho', fmtDegMin(c.ho), ''),
          BreakdownRow('Zenith distance 90° - Ho', fmtDegMin(90 - c.ho), ''),
          BreakdownRow('Declination at noon', fmtLat(sun.dec), ''),
          BreakdownRow('Latitude', fmtLat(lat), '', strong: true),
        ]),
      ]),
    ];
  }
}

// ------------------------------------------------------------ Polaris

class PolarisTool extends ToolScreen {
  const PolarisTool({super.key, super.store, super.useKeypad});
  @override
  State<PolarisTool> createState() => PolarisState();
}

class PolarisState extends ToolState<PolarisTool> {
  final lon = LatLonInput(false);
  final time = UtcInput();
  @override
  String get title => 'Latitude by Polaris';
  @override
  String get toolKey => 'polaris';
  @override
  List<Listenable> get extraListenables => [lon.listenable, time.listenable];
  @override
  Map<String, Object?> saveExtra() => {'lon': lon.toJson()};
  @override
  void loadExtra(Map<String, dynamic> j) => lon.load(j['lon']);
  @override
  void dispose() {
    lon.dispose();
    time.dispose();
    super.dispose();
  }

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(children: [UtcField('Time of sight', time), gap, LatLonField('DR longitude', lon)]),
        gap,
        ...instrumentCard(tc('eye', '20'), tc('ie', '0'), tc('temp', '10'), tc('press', '1010')),
        gap,
        SectionCard(children: [HsField('Sextant altitude of Polaris', tc('d'), tc('m'))]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    final lo = lon.value, t = time.value, eye = lbParse(tc('eye').text), hs = hsOf(tc('d'), tc('m'));
    if (lo == null || t == null || eye == null || hs == null) return needs('Enter time, longitude, height of eye and the altitude.');
    final c = correct(bodyName: 'Polaris', utc: t, hs: hs, eye: eye, ie: lbParse(tc('ie').text) ?? 0, temp: lbParse(tc('temp').text) ?? 10, press: lbParse(tc('press').text) ?? 1010)!;
    final lat = latitudeByPolaris(ho: c.ho, utc: t, lon: lo);
    final p = starPlace(starByName('Polaris')!, t);
    return [
      SectionCard(children: [ResultHero(label: 'Latitude', value: fmtLat(lat), unit: '', caption: 'Solved exactly from Polaris\' place, no tables')]),
      gap,
      SectionCard(children: [
        BreakdownTable(rows: [
          BreakdownRow('Observed altitude Ho', fmtDegMin(c.ho), ''),
          BreakdownRow('Polaris declination', fmtLat(p.dec), ''),
          BreakdownRow('LHA Polaris', fmtDegMin(norm360(p.gha + lo)), ''),
          BreakdownRow('Azimuth of Polaris', fmtBearing(reduce(ap: Position(lat, lo), gha: p.gha, dec: p.dec).zn), ''),
        ]),
      ]),
    ];
  }
}

// ------------------------------------------------------------ sunrise, sunset, twilight

class SunTimesTool extends ToolScreen {
  const SunTimesTool({super.key, super.store, super.useKeypad});
  @override
  State<SunTimesTool> createState() => SunTimesState();
}

class SunTimesState extends ToolState<SunTimesTool> {
  final lat = LatLonInput(true), lon = LatLonInput(false);
  final day = UtcInput();
  @override
  String get title => 'Sun and Moon: rise, set, twilight';
  @override
  String get toolKey => 'suntimes';
  @override
  List<Listenable> get extraListenables => [lat.listenable, lon.listenable, day.listenable];
  @override
  Map<String, Object?> saveExtra() => {'lat': lat.toJson(), 'lon': lon.toJson()};
  @override
  void loadExtra(Map<String, dynamic> j) {
    lat.load(j['lat']);
    lon.load(j['lon']);
  }

  @override
  void dispose() {
    lat.dispose();
    lon.dispose();
    day.dispose();
    super.dispose();
  }

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(children: [
          UtcField('Date', day),
          gap,
          LatLonField('Latitude', lat),
          gap,
          LatLonField('Longitude', lon),
          gap,
          NumberField(label: 'Ship\'s time zone (optional)', unit: 'h', controller: tc('zone'), allowNegative: true, required: false, hint: 'e.g. +8 for UTC+8; shows ship\'s time too'),
        ]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    final la = lat.value, lo = lon.value, d = day.value;
    if (la == null || lo == null || d == null) return needs('Enter the date and position.');
    final p = Position(la, lo);
    final zone = lbParse(tc('zone').text);
    String f(DateTime? t) {
      if (t == null) return 'none';
      final z = zone == null ? '' : '   ${fmtUtc(t.add(Duration(minutes: (zone * 60).round()))).substring(11, 16)} ship';
      return '${fmtUtc(t).substring(11, 16)} UTC$z';
    }

    final ev = {for (final e in SunEvent.values) e: sunEvent(e, d, p)};
    final rise = ev[SunEvent.sunrise];
    return [
      SectionCard(children: [
        ResultHero(label: 'Sunrise', value: f(rise).split(' ').first, unit: 'UTC', caption: rise == null ? null : 'Bearing ${fmtBearing(azimuthNow(Body.sun, rise, p))}'),
        gap,
        ResultHero(label: 'Sunset', value: f(ev[SunEvent.sunset]).split(' ').first, unit: 'UTC'),
      ]),
      gap,
      SectionCard(children: [
        BreakdownTable(initiallyOpen: true, title: 'All times', rows: [
          BreakdownRow('Astronomical twilight (dawn)', f(ev[SunEvent.astronomicalDawn]), ''),
          BreakdownRow('Nautical twilight (dawn)', f(ev[SunEvent.nauticalDawn]), ''),
          BreakdownRow('Civil twilight (dawn)', f(ev[SunEvent.civilDawn]), ''),
          BreakdownRow('Sunrise', f(rise), ''),
          BreakdownRow('Meridian passage', f(meridianPassage(day: d, lon: lo)), ''),
          BreakdownRow('Sunset', f(ev[SunEvent.sunset]), ''),
          BreakdownRow('Civil twilight (dusk)', f(ev[SunEvent.civilDusk]), ''),
          BreakdownRow('Nautical twilight (dusk)', f(ev[SunEvent.nauticalDusk]), ''),
          BreakdownRow('Astronomical twilight (dusk)', f(ev[SunEvent.astronomicalDusk]), ''),
        ]),
      ]),
      gap,
      SectionCard(title: 'Moon', children: [
        Builder(builder: (context) {
          final start = DateTime.utc(d.year, d.month, d.day).subtract(Duration(minutes: ((lo / 15) * 60).round())); // local day
          final mr = moonRiseSet(start, p);
          final lit = moonIllumination(d) * 100;
          final ang = moonPhaseAngle(d);
          final name = lit < 2 ? 'New Moon' : lit > 98 ? 'Full Moon' : '${ang < 180 ? 'Waxing' : 'Waning'} ${lit < 50 ? 'crescent' : 'gibbous'}';
          String day(DateTime t) => fmtUtc(t).substring(0, 16);
          return BreakdownTable(initiallyOpen: true, title: 'Moonrise, moonset and phases', rows: [
            BreakdownRow('Moonrise', mr.rises.isEmpty ? 'none this day' : mr.rises.map(f).join(', '), ''),
            BreakdownRow('Moonset', mr.sets.isEmpty ? 'none this day' : mr.sets.map(f).join(', '), ''),
            BreakdownRow('Phase', '$name, ${lit.toStringAsFixed(0)} % lit', ''),
            BreakdownRow('Next new Moon', day(nextMoonPhase(d, 0)), 'UTC'),
            BreakdownRow('Next first quarter', day(nextMoonPhase(d, 90)), 'UTC'),
            BreakdownRow('Next full Moon', day(nextMoonPhase(d, 180)), 'UTC'),
            BreakdownRow('Next last quarter', day(nextMoonPhase(d, 270)), 'UTC'),
          ]);
        }),
      ]),
      gap,
      const StatusChip(LbStatus.note('Star sights: between civil and nautical twilight.')),
    ];
  }
}

// ------------------------------------------------------------ star identification

class StarIdTool extends ToolScreen {
  const StarIdTool({super.key, super.store, super.useKeypad});
  @override
  State<StarIdTool> createState() => StarIdState();
}

class StarIdState extends ToolState<StarIdTool> {
  final lat = LatLonInput(true), lon = LatLonInput(false);
  final time = UtcInput();
  @override
  String get title => 'Star identification';
  @override
  String get toolKey => 'starid';
  @override
  List<Listenable> get extraListenables => [lat.listenable, lon.listenable, time.listenable];
  @override
  Map<String, Object?> saveExtra() => {'lat': lat.toJson(), 'lon': lon.toJson()};
  @override
  void loadExtra(Map<String, dynamic> j) {
    lat.load(j['lat']);
    lon.load(j['lon']);
  }

  @override
  void dispose() {
    lat.dispose();
    lon.dispose();
    time.dispose();
    super.dispose();
  }

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(children: [UtcField('Time of sight', time), gap, LatLonField('DR latitude', lat), gap, LatLonField('DR longitude', lon)]),
        gap,
        SectionCard(title: 'What you saw', children: [
          HsField('Altitude (sextant, roughly)', tc('d'), tc('m')),
          gap,
          NumberField(label: 'True bearing', unit: '°', controller: tc('zn')),
        ]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    final la = lat.value, lo = lon.value, t = time.value, h = hsOf(tc('d'), tc('m')), zn = lbParse(tc('zn').text);
    if (la == null || lo == null || t == null || h == null || zn == null) return needs('Enter time, position, altitude and bearing.');
    final c = identifyStar(ho: h, zn: zn, utc: t, p: Position(la, lo));
    return [
      SectionCard(children: [
        ResultHero(label: 'Most likely', value: c.first.name, unit: '', caption: '${c.first.separation.toStringAsFixed(1)}° from where you saw it'),
        gap,
        StatusChip(c.first.separation < 3
            ? const LbStatus.ok('A good match.')
            : const LbStatus.check('More than 3° off: check the bearing and time, or it may be the Moon or a dimmer star.')),
      ]),
      gap,
      SectionCard(children: [
        BreakdownTable(initiallyOpen: true, title: 'Candidates', rows: [for (final x in c) BreakdownRow(x.name, x.separation.toStringAsFixed(1), '°')]),
      ]),
    ];
  }
}
