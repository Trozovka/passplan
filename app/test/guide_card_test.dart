import 'package:flutter_test/flutter_test.dart';
import 'package:navbook/ui/components/components.dart';
import 'package:navbook/ui/theme/lb_theme.dart';
import 'package:navbook/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> show(WidgetTester tester, Size size, Map<String, dynamic> prefs) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildLbTheme(LbPalette.day),
      home: Scaffold(
        body: GuideCard(
          pageKey: 'x',
          prefs: prefs,
          setPref: (k, v) async => prefs[k] = v,
          steps: const [['First do this. ', Icons.add, 'Add adds one.'], ['Then save.']],
          note: 'A note.',
        ),
      ),
    ));
  }

  testWidgets('on a phone it is one slim line until tapped, and the choice is remembered', (tester) async {
    final prefs = <String, dynamic>{};
    await show(tester, const Size(390, 800), prefs);
    expect(find.text('How this page works'), findsOneWidget);
    expect(find.textContaining('First do this'), findsNothing);
    expect(tester.getSize(find.byType(GuideCard)).height, lessThan(60), reason: 'no taller than one button, so it does not crowd a phone page');
    await tester.tap(find.text('How this page works'));
    await tester.pump();
    expect(find.textContaining('First do this'), findsOneWidget);
    expect(find.text('A note.'), findsOneWidget);
    expect(prefs['guide_x'], isTrue);
  });

  testWidgets('on a wide screen it starts open; closing it is remembered', (tester) async {
    final prefs = <String, dynamic>{};
    await show(tester, const Size(1366, 800), prefs);
    expect(find.textContaining('First do this'), findsOneWidget);
    await tester.tap(find.text('How this page works'));
    await tester.pump();
    expect(find.textContaining('First do this'), findsNothing);
    expect(prefs['guide_x'], isFalse);
    await show(tester, const Size(1366, 800), prefs); // the page opened again later
    expect(find.textContaining('First do this'), findsNothing);
  });
}
