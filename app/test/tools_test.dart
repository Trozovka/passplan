// Tool screens give exactly what the core gives (Bowditch figures).
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:navbook/tools/celestial.dart';
import 'package:navbook/tools/passage.dart';
import 'package:navbook/tools/watch.dart';
import 'package:navbook/ui/components/components.dart';
import 'package:navbook/ui/theme/lb_theme.dart';
import 'package:navbook/ui/theme/tokens.dart';

import 'support/fonts.dart';

Future<T> pump<T extends State>(WidgetTester tester, Widget w, {LbPalette p = LbPalette.day, bool desktop = false}) async {
  tester.view.physicalSize = desktop ? const Size(1366, 900) : const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildLbTheme(p, desktop: desktop), home: w));
  await tester.pumpAndSettle();
  return tester.state<T>(find.byWidget(w));
}

void main() {
  setUpAll(loadTestFonts);

  testWidgets('great circle tool: Bowditch Ex 1 (4,693.8 nm, 253°)', (tester) async {
    final s = await pump<GreatCircleState>(tester, const GreatCircleTool(useKeypad: false), desktop: true);
    s.fromLat.value = -22;
    s.fromLon.value = 116;
    s.toLat.value = -20;
    s.toLon.value = 31;
    s.refresh();
    await tester.pumpAndSettle();
    final g = greatCircle(const Position(-22, 116), const Position(-20, 31));
    expect(g.distance, closeTo(4693.8, 0.5));
    expect(find.text(lbThousands(g.distance, 1)), findsOneWidget);
    expect(find.textContaining('Initial course 253.0°'), findsOneWidget);
    await expectLater(find.byType(GreatCircleTool), matchesGoldenFile('goldens/gc_dusk_desktop.png'));
  });

  testWidgets('current tool: Bowditch 908 Ex 2 (steer 083.5°)', (tester) async {
    final s = await pump<CurrentState>(tester, const CurrentTool(useKeypad: false));
    s.tc('set').text = '170';
    s.tc('drift').text = '2.5';
    s.tc('trk').text = '095';
    s.tc('stw').text = '12';
    s.refresh();
    await tester.pumpAndSettle();
    final r = courseToSteer(95, 12, const Vec(170, 2.5))!;
    expect(find.text('${r.steer.toStringAsFixed(1).padLeft(5, '0')}°'), findsOneWidget);
  });

  testWidgets('Moon sight (lower limb, big parallax) from a known position gives zero intercept', (tester) async {
    final s = await pump<SightState>(tester, const SightTool(useKeypad: false), desktop: true);
    final t = DateTime.utc(2026, 12, 1, 12);
    // somewhere the Moon is well up
    final mn = moon(t);
    final here = Position(mn.dec + 35 > 80 ? mn.dec - 35 : mn.dec + 35, normLon(-mn.gha + 20));
    s.lat.value = here.lat;
    s.lon.value = here.lon;
    s.tc('eye').text = '0.0001';
    final hc = reduce(ap: here, gha: mn.gha, dec: mn.dec).hc;
    // sextant altitude of the lower limb that corrects back to this Ho
    var hs = hc;
    for (var k = 0; k < 12; k++) {
      final c = correctAltitude(hs: hs, heightOfEyeM: 0.0001, semiDiameterMin: mn.semiDiameter, horizontalParallaxMin: mn.horizontalParallax, limb: Limb.lower);
      hs += hc - c.ho;
    }
    final e = s.sights.first;
    e.body = 'Moon';
    e.limb = Limb.lower;
    e.time.value = t;
    e.deg.text = '${hs.floor()}';
    e.min.text = ((hs - hs.floor()) * 60).toStringAsFixed(4);
    s.refresh();
    await tester.pumpAndSettle();
    expect(find.text('0.0'), findsWidgets); // intercept 0.0 nm
    expect(find.textContaining('Parallax'), findsNothing); // working is collapsed
    expect(tester.takeException(), isNull);
  });

  testWidgets('sight tool: three star sights from a known position give that position', (tester) async {
    final s = await pump<SightState>(tester, const SightTool(useKeypad: false), desktop: true, p: LbPalette.night);
    final t = DateTime.utc(2016, 3, 9, 8, 58, 27);
    const truth = Position(39.1, -45.4);
    s.lat.value = 39;
    s.lon.value = -45.5;
    s.tc('eye').text = '0.0001';
    s.tc('ie').text = '0';
    for (final (i, star) in ['Deneb', 'Antares', 'Alkaid'].indexed) {
      if (i > 0) s.addSight();
      final e = s.sights[i];
      e.body = star;
      e.time.value = t;
      // the sextant altitude that gives this Ho (undo refraction)
      final a = starPlace(starByName(star)!, t);
      final ho = reduce(ap: truth, gha: a.gha, dec: a.dec).hc;
      var hs = ho;
      for (var k = 0; k < 6; k++) {
        hs = ho + (correctAltitude(hs: hs, heightOfEyeM: 0.0001).ho - hs).abs();
      }
      e.deg.text = '${hs.floor()}';
      e.min.text = ((hs - hs.floor()) * 60).toStringAsFixed(3);
    }
    s.refresh();
    await tester.pumpAndSettle();
    expect(find.text('39°06.0\' N'), findsOneWidget); // 39.1 N
    await expectLater(find.byType(SightTool), matchesGoldenFile('goldens/sight_night_desktop.png'));
  });
}
