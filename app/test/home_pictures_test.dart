import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:navbook/screens/shell.dart';
import 'package:navbook/services/licence.dart';
import 'package:navbook/store.dart';
import 'package:navbook/ui/theme/lb_theme.dart';
import 'package:navbook/ui/theme/tokens.dart';

import 'support/fonts.dart';

void main() {
  setUpAll(loadTestFonts);
  for (final (name, p, desktop) in [('day_phone', LbPalette.day, false), ('dusk_desktop', LbPalette.dusk, true), ('night_phone', LbPalette.night, false)]) {
    testWidgets('home $name', (tester) async {
      licence.debugSetPremium(false);
      tester.view.physicalSize = desktop ? const Size(1366, 900) : const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildLbTheme(p, desktop: desktop), home: AppShell(store: AppStore())));
      await tester.pumpAndSettle();
      await expectLater(find.byType(AppShell), matchesGoldenFile('goldens/home_$name.png'));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Loadbook'), findsNothing); // shared code must not leak the other app's name
    });
  }
}
