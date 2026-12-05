// Every tile opens its tool; Pro tools are locked without Pro.
import 'package:navbook/passage/sea_data.dart';
import 'package:core/core.dart';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:navbook/screens/home.dart';
import 'package:navbook/screens/shell.dart';
import 'package:navbook/services/licence.dart';
import 'package:navbook/store.dart';
import 'package:navbook/ui/theme/lb_theme.dart';
import 'package:navbook/ui/theme/tokens.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1600, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: buildLbTheme(LbPalette.dusk, desktop: true), home: AppShell(store: AppStore())));
  await tester.pumpAndSettle();
}

void main() {
  // The sea lane data is read from the asset files directly, as in p2p_test.
  setUpAll(() => SeaData.use(SeaData(
        SeaNetwork.fromBytes(File('assets/sea/marnet20.srn').readAsBytesSync()),
        SeaCoast.fromBytes(File('assets/sea/coast.scp').readAsBytesSync()),
        SeaPorts.fromTsv(File('assets/sea/ports.tsv').readAsStringSync()),
      )));
  for (final (_, tools) in toolGroups) {
    for (final t in tools) {
      testWidgets('${t.title} opens', (tester) async {
        licence.debugSetPremium(true);
        await _pump(tester);
        await tester.scrollUntilVisible(find.text(t.title), 300, scrollable: find.byType(Scrollable).last);
        await tester.ensureVisible(find.text(t.title));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.title));
        await tester.pumpAndSettle();
        expect(find.byType(BackButton), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('without Pro, Sight reduction shows the Pro sheet', (tester) async {
    licence.debugSetPremium(false);
    await _pump(tester);
    await tester.tap(find.text('Sight reduction and fix'));
    await tester.pumpAndSettle();
    expect(find.text('Sight reduction and fix is part of Pro'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });
}
