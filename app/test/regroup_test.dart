import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:navbook/screens/home.dart';
import 'package:navbook/store.dart';
import 'package:navbook/tools/handling.dart';
import 'package:navbook/ui/components/components.dart';
import 'package:navbook/ui/theme/lb_theme.dart';
import 'package:navbook/ui/theme/tokens.dart';

void main() {
  test('every tool is in exactly one group; Celestial is last', () {
    final keys = [for (final (_, tools) in toolGroups) ...tools.map((t) => t.key)];
    expect(keys.toSet().length, keys.length);
    expect(keys.length, 32);
    expect(toolGroups.last.$1, 'Celestial');
    expect(toolGroups.map((g) => g.$1), containsAll(['Passage', 'Position', 'Watchkeeping', 'Tides and UKC', 'Ship handling', 'Compass', 'Fuel and performance']));
  });

  testWidgets('hiding the celestial tools keeps only Sun and Moon times', (tester) async {
    tester.view.physicalSize = const Size(1366, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = AppStore();
    await tester.pumpWidget(MaterialApp(theme: buildLbTheme(LbPalette.dusk), home: HomeScreen(store: store)));
    await tester.pump();
    expect(find.text('Sight reduction and fix'), findsOneWidget);
    expect(find.text('Celestial'), findsOneWidget);
    store.prefs['hideCelestial'] = true;
    store.notifyListeners();
    await tester.pump();
    expect(find.text('Sight reduction and fix'), findsNothing);
    expect(find.text('Almanac'), findsNothing);
    expect(find.text('Sun and Moon times'), findsOneWidget);
    expect(find.text('Wheel-over, turning and stopping'), findsOneWidget);
  });

  testWidgets('tidal window for a draft: 12.0 m draft over 11.4 m needs 2.90 m; window 0400 to 0800', (tester) async {
    tester.view.physicalSize = const Size(1366, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildLbTheme(LbPalette.dusk), home: const TideTool(useKeypad: false)));
    final s = tester.state<TideState>(find.byType(TideTool));
    // LW 0.9 m at 0000, HW 4.9 m at 0600: mid-height 2.9 m is reached at 0300.
    s.t1.date.value = DateTime.utc(2026, 12, 1);
    s.t1.h.text = '00';
    s.t1.mi.text = '00';
    s.t1.s.text = '00';
    s.t2.date.value = DateTime.utc(2026, 12, 1);
    s.t2.h.text = '06';
    s.t2.mi.text = '00';
    s.t2.s.text = '00';
    s.tc('h1').text = '0.9';
    s.tc('h2').text = '4.9';
    s.tc('wdraft').text = '12.0';
    s.tc('wdepth').text = '11.4';
    s.tc('wukc').text = '1.5';
    s.tc('wsq').text = '0.8';
    await tester.pump();
    expect(find.text('Height of tide needed'), findsOneWidget);
    expect(find.text('2.90'), findsWidgets);
    expect(find.byWidgetPredicate((w) => w is ResultHero && w.value.startsWith('03:00')), findsOneWidget);
  });
}
