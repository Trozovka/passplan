import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/components/components.dart';
import '../ui/nav_fields.dart';
import '../ui/tool_screen.dart';
import 'celestial.dart';
import 'common.dart';

/// Gyro and magnetic compass error by azimuth (any time) or amplitude
/// (Sun rising or setting), with deviation from the variation.
class CompassErrorTool extends ToolScreen {
  const CompassErrorTool({super.key, super.store, super.useKeypad});
  @override
  State<CompassErrorTool> createState() => CompassErrorState();
}

enum CeMode { azimuth, amplitude }

class CompassErrorState extends ToolState<CompassErrorTool> {
  final lat = LatLonInput(true), lon = LatLonInput(false);
  final time = UtcInput();
  String bodyName = 'Sun';
  CeMode mode = CeMode.azimuth;
  bool rising = true;
  @override
  String get title => 'Compass error';
  @override
  String get toolKey => 'compass';
  @override
  List<Listenable> get extraListenables => [lat.listenable, lon.listenable, time.listenable];
  @override
  Map<String, Object?> saveExtra() => {'lat': lat.toJson(), 'lon': lon.toJson(), 'body': bodyName, 'mode': mode.name, 'rising': rising};
  @override
  void loadExtra(Map<String, dynamic> j) {
    lat.load(j['lat']);
    lon.load(j['lon']);
    bodyName = (j['body'] as String?) ?? 'Sun';
    mode = CeMode.values.asNameMap()[j['mode']] ?? CeMode.azimuth;
    rising = j['rising'] != false;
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
        SegmentedButton<CeMode>(
          showSelectedIcon: false,
          segments: const [ButtonSegment(value: CeMode.azimuth, label: Text('Azimuth (any time)')), ButtonSegment(value: CeMode.amplitude, label: Text('Amplitude (rise / set)'))],
          selected: {mode},
          onSelectionChanged: (v) => set(() => mode = v.first),
        ),
        gap,
        SectionCard(children: [
          if (mode == CeMode.azimuth) ...[BodyPicker(value: bodyName, onChanged: (v) => set(() => bodyName = v)), gap],
          if (mode == CeMode.amplitude) ...[
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [ButtonSegment(value: true, label: Text('Sunrise')), ButtonSegment(value: false, label: Text('Sunset'))],
              selected: {rising},
              onSelectionChanged: (v) => set(() => rising = v.first),
            ),
            gap,
            const StatusChip(LbStatus.note('Take the bearing when the Sun\'s centre is on the celestial horizon: lower limb about half a diameter above the sea horizon.')),
            gap,
          ],
          UtcField('Time of bearing', time),
          gap,
          LatLonField('Latitude', lat),
          gap,
          LatLonField('Longitude', lon),
        ]),
        gap,
        SectionCard(title: 'Bearing taken', children: [
          twoUp(
            NumberField(label: 'Gyro bearing', unit: '°', controller: tc('gyro'), required: false),
            NumberField(label: 'Magnetic compass bearing', unit: '°', controller: tc('mag'), required: false),
          ),
          gap,
          NumberField(label: 'Variation (from the chart)', unit: '°', controller: tc('var'), allowNegative: true, required: false, hint: '+ East, - West'),
        ]),
      ];

  String _err(double e) => '${e.abs().toStringAsFixed(1)}° ${e >= 0 ? 'E' : 'W'}${e.abs() < 0.05 ? '' : e >= 0 ? ' (compass reads low)' : ' (compass reads high)'}';

  @override
  List<Widget> results(BuildContext context) {
    final la = lat.value, lo = lon.value, t = time.value;
    if (la == null || lo == null || t == null) return needs('Enter time and position.');
    final p = Position(la, lo);
    double trueBrg;
    String how;
    if (mode == CeMode.azimuth) {
      final a = placeOf(bodyName, t);
      trueBrg = reduce(ap: p, gha: a.gha, dec: a.dec).zn;
      how = 'True azimuth of $bodyName at ${fmtUtc(t)}';
    } else {
      final s = body(Body.sun, t);
      trueBrg = amplitudeBearing(dec: s.dec, lat: la, rising: rising);
      how = 'True amplitude bearing (declination ${fmtLat(s.dec)})';
    }
    final gyro = lbParse(tc('gyro').text), mag = lbParse(tc('mag').text), variation = lbParse(tc('var').text);
    final rows = <BreakdownRow>[BreakdownRow(how, fmtBearing(trueBrg), '')];
    final cards = <Widget>[];
    if (gyro != null) {
      final ge = compassError(trueBearing: trueBrg, observedBearing: gyro);
      cards.add(ResultHero(label: 'Gyro error', value: _err(ge), unit: ''));
      rows.add(BreakdownRow('Gyro bearing', fmtBearing(gyro), ''));
    }
    if (mag != null) {
      final ce = compassError(trueBearing: trueBrg, observedBearing: mag);
      if (cards.isNotEmpty) cards.add(gap);
      cards.add(ResultHero(label: 'Magnetic compass error', value: _err(ce), unit: ''));
      rows.add(BreakdownRow('Compass bearing', fmtBearing(mag), ''));
      if (variation != null) {
        final dev = ce - variation;
        cards.addAll([gap, ResultHero(label: 'Deviation', value: _err(dev).split(' (').first, unit: '', caption: 'Compass error minus variation')]);
        rows.add(BreakdownRow('Variation', '${variation.abs().toStringAsFixed(1)}° ${variation >= 0 ? 'E' : 'W'}', ''));
      }
    }
    if (cards.isEmpty) cards.add(ResultHero(label: 'True bearing', value: fmtBearing(trueBrg), unit: '', caption: 'Enter the gyro or compass bearing for the error'));
    return [SectionCard(children: cards), gap, SectionCard(children: [BreakdownTable(initiallyOpen: true, rows: rows)])];
  }
}
