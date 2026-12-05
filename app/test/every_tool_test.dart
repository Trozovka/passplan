// Every PassPlan tool, with real figures, at phone, Windows and 140 % text.
// Expected answers come from Bowditch worked examples where one exists,
// otherwise from the core (itself tested against Bowditch / Meeus).
import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:navbook/tools/celestial.dart';
import 'package:navbook/tools/compass.dart';
import 'package:navbook/tools/engine.dart';
import 'package:navbook/tools/handling.dart';
import 'package:navbook/tools/more.dart';
import 'package:navbook/tools/plots.dart';
import 'package:navbook/tools/quick.dart';
import 'package:navbook/tools/passage.dart';
import 'package:navbook/tools/units.dart';
import 'package:navbook/tools/watch.dart';
import 'package:navbook/ui/nav_fields.dart';
import 'package:navbook/ui/theme/lb_theme.dart';
import 'package:navbook/ui/theme/tokens.dart';

import 'support/fonts.dart';

double cosDeg(double d) => math.cos(d * math.pi / 180);
double dm(num d, double mi) => d.sign * (d.abs() + mi / 60);

/// The sextant altitude that corrects to [ho] (eye 0, standard conditions).
double hsFor(double ho) {
  var hs = ho;
  for (var i = 0; i < 8; i++) {
    hs += ho - correctAltitude(hs: hs, heightOfEyeM: 0).ho;
  }
  return hs;
}

void setHs(TextEditingController d, TextEditingController m, double hs) {
  d.text = '${hs.floor()}';
  m.text = ((hs - hs.floor()) * 60).toStringAsFixed(4);
}

class Case {
  final String name;
  final Widget Function() make;
  final void Function(dynamic s) fill;
  final List<String> expectText; // must appear somewhere
  const Case(this.name, this.make, this.fill, this.expectText);
}

final t2016 = DateTime.utc(2016, 3, 9, 8, 58, 27);

final cases = <Case>[
  Case('Speed, distance, time (240 nm in 20 h = 12.00 kn)', () => const SdtTool(useKeypad: false), (s) {
    s.tc('d').text = '240';
    s.tc('h').text = '20';
  }, ['12.00']),
  Case('True, magnetic, compass (C 100, dev 3 W, var 10 E: M 097, T 107)', () => const CourseTool(useKeypad: false), (s) {
    s.tc('c').text = '100';
    s.tc('var').text = '10';
    s.tc('dev').text = '-3';
  }, ['097.0°', '107.0°', '7.0° E']),
  Case('Wheel-over (000 to 090, R 0.5 nm, run 185 m: 0.60 nm; stop 0.19 nm)', () => const TurnTool(useKeypad: false), (s) {
    s.tc('c1').text = '0';
    s.tc('c2').text = '90';
    s.tc('spd').text = '12';
    s.tc('r').text = '0.5';
    s.tc('f').text = '185.2';
    s.tc('sd').text = '1.5';
    s.tc('sv').text = '14';
    s.tc('sdisp').text = '60000';
    s.tc('disp').text = '30000';
    s.tc('snow').text = '7';
  }, ['0.60', '0.19', 'starboard']),
  Case('Cross-track (3 nm north of an eastward leg on the equator: 3.00 nm to port)', () => const XtdTool(useKeypad: false), (s) {
    final x = s as XtdState;
    void set(LatLonInput i, double deg, double min, bool ne) {
      i.deg.text = '$deg'.replaceAll('.0', '');
      i.min.text = '$min';
      i.hemi.value = ne;
    }

    set(x.aLat, 0, 0, true);
    set(x.aLon, 0, 0, true);
    set(x.bLat, 0, 0, true);
    set(x.bLon, 2, 0, true);
    set(x.sLat, 0, 3, true);
    set(x.sLon, 1, 0, true);
  }, ['3.00', 'port']),
  Case('Dead reckoning (Bowditch 1220: 15°50.7N 152°00.7E)', () => const DeadReckoningTool(useKeypad: false), (s) {
    s.lat.value = dm(15, 3.7);
    s.lon.value = dm(151, 26.8);
    s.tc('course').text = '35';
    s.tc('dist').text = '57.4';
  }, ["15°50.7' N", "152°00.7' E"]),
  Case('ETA arrival (240 nm at 12 kn from 17:23 = 13:23 next day, 20h 00m)', () => const EtaTool(useKeypad: false), (s) {
    s.tc('dist').text = '240';
    s.tc('speed').text = '12';
    s.dep.value = DateTime.utc(2026, 11, 30, 17, 23);
  }, ['13:23', '1 Dec 2026', '20h 00m']),
  Case('ETA with zones (Manila UTC+8 to a UTC+7 port)', () => const EtaTool(useKeypad: false), (s) {
    s.tc('dist').text = '1200';
    s.tc('speed').text = '12';
    s.dep.value = DateTime.utc(2026, 12, 1, 8);
    s.depZone = 480;
    s.arrZone = 420;
  }, ['11:00', '5 Dec 2026', 'UTC+07:00', '2026-12-05 04:00:00']),
  Case('ETA required speed (12.00 kn)', () => const EtaTool(useKeypad: false), (s) {
    s.mode = EtaMode.speed;
    s.tc('dist').text = '1200';
    s.dep.value = DateTime.utc(2026, 12, 1, 8);
    s.arr.value = DateTime.utc(2026, 12, 5, 11);
    s.depZone = 480;
    s.arrZone = 420;
  }, ['12.00']),
  Case('ETA scenarios (10 kn is 4 h later)', () => const EtaTool(useKeypad: false), (s) {
    s.mode = EtaMode.scenarios;
    s.tc('dist').text = '240';
    s.tc('speed').text = '12';
    s.dep.value = DateTime.utc(2026, 11, 30, 17, 23);
  }, ['10.0 kn', '+4h 00m', 'as plan']),
  Case('ETA voyage progress (1h 36m behind)', () => const EtaTool(useKeypad: false), (s) {
    s.mode = EtaMode.progress;
    s.tc('dist').text = '1000';
    s.tc('speed').text = '12.5';
    s.dep.value = DateTime.utc(2026, 12, 1);
    s.now.value = DateTime.utc(2026, 12, 2);
    s.tc('remain').text = '720';
  }, ['Behind the plan', '1h 36m', '280.0 nm made', '12.9 kn from here']),
  Case('Almanac (Nautical Almanac 9 Mar 2016: Deneb GHA 351°36.3\', Dec N45°20.2\')', () => const AlmanacTool(useKeypad: false), (s) {
    s.bodyName = 'Deneb';
    s.time.value = t2016;
  }, ["351°36.3'", "45°20.2' N"]),
  Case('Noon latitude', () => const NoonTool(useKeypad: false), (s) {
    s.lon.value = 0.0;
    s.day.value = DateTime.utc(2026, 12, 1, 12);
    s.tc('eye').text = '0';
    s.tc('ie').text = '0';
    s.limb = Limb.lower;
    final lan = meridianPassage(day: DateTime.utc(2026, 12, 1), lon: 0);
    final sun = body(Body.sun, lan);
    final ho = 90 - (40 - sun.dec); // observer at 40N, Sun to the south
    // lower limb: Hs is lower by SD
    // lower limb: take off the semi-diameter and the parallax the tool will add back
    final pa = sun.horizontalParallax * cosDeg(ho);
    setHs(s.tc('d'), s.tc('m'), hsFor(ho - sun.semiDiameter / 60 - pa / 60));
  }, ["40°00.0' N"]),
  Case('Latitude by Polaris (exact: 35°00.0\' N)', () => const PolarisTool(useKeypad: false), (s) {
    s.lon.value = -45.0;
    s.time.value = t2016;
    s.tc('eye').text = '0';
    final p = starPlace(starByName('Polaris')!, t2016);
    setHs(s.tc('d'), s.tc('m'), hsFor(reduce(ap: const Position(35, -45), gha: p.gha, dec: p.dec).hc));
  }, ["35°00.0' N"]),
  Case('Sunrise, sunset (equator, equinox)', () => const SunTimesTool(useKeypad: false), (s) {
    s.lat.value = 0.0;
    s.lon.value = 0.0;
    s.day.value = DateTime.utc(2026, 3, 20);
    s.tc('zone').text = '8';
  }, ['Sunrise', 'Meridian passage']),
  Case('Star identification (Antares)', () => const StarIdTool(useKeypad: false), (s) {
    s.lat.value = 39.0;
    s.lon.value = -45.4;
    s.time.value = t2016;
    final a = starPlace(starByName('Antares')!, t2016);
    final r = reduce(ap: const Position(39, -45.4), gha: a.gha, dec: a.dec);
    setHs(s.tc('d'), s.tc('m'), r.hc + 0.4);
    s.tc('zn').text = (r.zn + 1).toStringAsFixed(1);
  }, ['Antares', 'A good match.']),
  Case('Compass error by azimuth (gyro reads 2° low: 2.0° E)', () => const CompassErrorTool(useKeypad: false), (s) {
    s.lat.value = 39.0;
    s.lon.value = -45.4;
    s.time.value = t2016;
    s.bodyName = 'Deneb';
    final a = starPlace(starByName('Deneb')!, t2016);
    final zn = reduce(ap: const Position(39, -45.4), gha: a.gha, dec: a.dec).zn;
    s.tc('gyro').text = (zn - 2).toStringAsFixed(3);
    s.tc('mag').text = (zn - 5).toStringAsFixed(3);
    s.tc('var').text = '-3';
  }, ['2.0° E (compass reads low)', '8.0° E']),
  Case('True wind (head wind: 5 kn from ahead)', () => const WindTool(useKeypad: false), (s) {
    s.tc('hdg').text = '0';
    s.tc('spd').text = '15';
    s.tc('rel').text = '0';
    s.tc('aws').text = '20';
  }, ['000.0°', '5.0', 'Force 2']),
  Case('Radar CPA (stationary target dead ahead: CPA 0, TCPA 24 min)', () => const CpaTool(useKeypad: false), (s) {
    s.tc('oc').text = '0';
    s.tc('os').text = '12';
    s.tc('b1').text = '0';
    s.tc('r1').text = '6';
    s.tc('b2').text = '0';
    s.tc('r2').text = '4.8';
    s.tc('min').text = '6';
  }, ['0.00', '24.0']),
  Case('Squat and UKC (Cb 0.8, 10 kn: squat 0.80, UKC 1.30)', () => const SquatTool(useKeypad: false), (s) {
    s.tc('draft').text = '13.1';
    s.tc('cb').text = '0.8';
    s.tc('speed').text = '10';
    s.tc('depth').text = '14';
    s.tc('tide').text = '1.2';
    s.tc('req').text = '1.0';
  }, ['1.30', '0.80']),
  Case('Tides (half time = half range: 2.10 m)', () => const TideTool(useKeypad: false), (s) {
    s.t1.value = DateTime.utc(2026, 12, 1, 6);
    s.t2.value = DateTime.utc(2026, 12, 1, 12, 12);
    s.at.value = DateTime.utc(2026, 12, 1, 9, 6);
    s.tc('h1').text = '0.4';
    s.tc('h2').text = '3.8';
    s.tc('want').text = '2.1';
  }, ['2.10', '09:06-12:12']),
  Case('Anchoring (20 m + 7.5 m hawse, 5:1 = 5.0 shackles)', () => const AnchorTool(useKeypad: false), (s) {
    s.tc('depth').text = '20';
    s.tc('hawse').text = '7.5';
    s.tc('ratio').text = '5';
    s.tc('loa').text = '190';
  }, ['5.0', '325']),
  Case('Propeller slip (10.0 %)', () => const SlipTool(useKeypad: false), (s) {
    s.tc('pitch').text = '4.5';
    s.tc('rpm').text = '100';
    s.tc('hours').text = '24';
    s.tc('obs').text = '315';
  }, ['10.0']),
  Case('Fuel (cube law 30 t at 14 kn = 18.9 t at 12 kn)', () => const FuelTool(useKeypad: false), (s) {
    s.tc('v1').text = '14';
    s.tc('c1').text = '30';
    s.tc('v2').text = '12';
    s.tc('dist').text = '3600';
    s.tc('rob').text = '400';
    s.tc('res').text = '50';
  }, ['18.9']),
  Case('Unit converter', () => const UnitConverterScreen(), (s) {}, ['Metric tons']),
  Case('Noon report (23 h day, 11.50 kn, slip 21.1 %)', () => const NoonReportTool(useKeypad: false), (s) {
    s.prev.value = DateTime.utc(2024, 2, 23, 15);
    s.now.value = DateTime.utc(2024, 2, 24, 14);
    s.tc('dist').text = '264.5';
    s.tc('pitch').text = '4.5';
    s.tc('rpm').text = '100';
    s.tc('fo').text = '23';
    s.tc('dtg').text = '3000';
  }, ['11.50', '23 h 00 min', '21.1', '24.0']),
  Case('Tidal stream (2.3 kn between 3.0 springs and 1.5 neaps)', () => const TidalStreamTool(useKeypad: false), (s) {
    s.tc('sr').text = '3';
    s.tc('nr').text = '1.5';
    s.tc('msr').text = '4';
    s.tc('mnr').text = '2';
    s.tc('hw').text = '3.6';
    s.tc('lw').text = '0.6';
  }, ['2.3']),
  Case('Horizon and light range (Bowditch: 120 ft eye = 12.8 nm)', () => const HorizonTool(useKeypad: false), (s) {
    s.tc('eye').text = '${120 * 0.3048}';
    s.tc('light').text = '${150 * 0.3048}';
    s.tc('nominal').text = '20';
  }, ['12.8', '27.1']),
  Case('Dew point and ventilation', () => const WeatherSumsTool(useKeypad: false), (s) {
    s.tc('od').text = '25';
    s.tc('ow').text = '20';
    s.tc('hd').text = '28';
    s.tc('hw').text = '26';
    s.tc('x1').text = '10';
    s.tc('y1').text = '100';
    s.tc('x2').text = '20';
    s.tc('y2').text = '200';
    s.tc('x').text = '12.5';
    s.tc('zlon').text = '120';
  }, ['ventilate', '125.0000', '-8']),
  Case('Deviation card (B 3.0, C 2.0)', () => const DeviationTool(useKeypad: false), (s) {
    final d = [2, 4, 3, 0, -2, -4, -3, 0];
    for (var i = 0; i < 8; i++) {
      s.tc('d$i').text = '${d[i]}';
    }
  }, ['B (fore-and-aft)', '3.00', '2.00']),
  Case('Harmonic tide (workbook example: 2.24 m at 0000, HW 2.69, LW 0.50)', () => const HarmonicTideTool(useKeypad: false), (s) {
    final v = {'ml': '1.67', 'sc': '-0.1', 'gM2': '323', 'hM2': '0.81', 'gS2': '18', 'hS2': '0.32', 'gK1': '115', 'hK1': '0.3', 'gO1': '60', 'hO1': '0.3', 'f4': '12', 'F4': '0.022', 'f6': '227', 'F6': '0.014',
      'dM2a': '109', 'dM2f': '0.90', 'dS2a': '13', 'dS2f': '1.11', 'dK1a': '144', 'dK1f': '1.06', 'dO1a': '349', 'dO1f': '1.04',
      'nM2a': '132', 'nM2f': '0.92', 'nS2a': '13', 'nS2f': '1.12', 'nK1a': '143', 'nK1f': '1.06', 'nO1a': '14', 'nO1f': '1.08', 'hh': '0', 'mm': '0'};
    for (final e in v.entries) {
      s.tc(e.key).text = e.value;
    }
  }, ['2.24', '2.69', '0.50', 'High water']),
  Case('Sky view (Deneb is up at 39N 045W, 9 Mar 2016 0858 UT)', () => const SkyTool(useKeypad: false), (s) {
    s.lat.value = 39.0;
    s.lon.value = -45.4;
    s.time.value = t2016;
  }, ['Deneb', 'Above the horizon']),
  Case('Sun and Moon times (Moon phases listed)', () => const SunTimesTool(useKeypad: false), (s) {
    s.lat.value = 14.6;
    s.lon.value = 121.0;
    s.day.value = DateTime.utc(2026, 12, 1);
  }, ['Moonrise', 'Next full Moon', 'Astronomical twilight (dawn)']),
];

void main() {
  setUpAll(loadTestFonts);
  for (final c in cases) {
    for (final (size, scale, label) in [(const Size(412, 3600), 1.0, 'phone'), (const Size(1366, 2600), 1.0, 'windows'), (const Size(412, 5200), 1.4, 'phone 140%')]) {
      testWidgets('${c.name} - $label', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final w = c.make();
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildLbTheme(LbPalette.day, desktop: size.width > 900),
          builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
          home: w,
        ));
        await tester.pumpAndSettle();
        final s = tester.state(find.byWidget(w)) as dynamic;
        c.fill(s);
        s.refresh();
        await tester.pumpAndSettle();
        for (final e in c.expectText) {
          expect(find.textContaining(e, skipOffstage: false), findsWidgets, reason: 'expected "$e" on screen');
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
  test('fmtDegMin rounds 59.96\' up to the next degree', () {
    expect(fmtDegMin(10.99994), "11°00.0'");
  });
}
