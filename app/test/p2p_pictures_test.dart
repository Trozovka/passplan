import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:navbook/passage/map_view.dart';
import 'package:navbook/passage/sea_data.dart';
import 'package:navbook/services/licence.dart';
import 'package:navbook/tools/p2p.dart';
import 'package:navbook/ui/theme/lb_theme.dart';
import 'package:navbook/ui/theme/tokens.dart';

import 'support/fonts.dart';

/// Pictures of the Port to port page, to see a layout change at once.
void main() {
  setUpAll(loadTestFonts);
  final data = SeaData(
    SeaNetwork.fromBytes(File('assets/sea/marnet20.srn').readAsBytesSync()),
    SeaCoast.fromBytes(File('assets/sea/coast.scp').readAsBytesSync()),
    SeaPorts.fromTsv(File('assets/sea/ports.tsv').readAsStringSync()),
  );
  for (final (name, p, size) in [('day_desktop', LbPalette.day, const Size(1366, 2000)), ('night_phone', LbPalette.night, const Size(412, 3300))]) {
    testWidgets('port to port $name', (tester) async {
      SeaData.use(data);
      licence.debugSetPremium(false);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildLbTheme(p, desktop: size.width > 900), home: const P2pTool(useKeypad: false)));
      await tester.pumpAndSettle();
      final s = tester.state<P2pState>(find.byType(P2pTool));
      s.choose('SGKEP', 'Piraeus');
      s.dep.value = DateTime.utc(2026, 12, 3, 8);
      s.tc('fo').text = '24.5';
      s.tc('do').text = '1.2';
      await tester.pump();
      await tester.runAsync(Coast.load);
      await tester.pumpAndSettle();
      await expectLater(find.byType(P2pTool), matchesGoldenFile('goldens/p2p_$name.png'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('port to port map: a Pacific crossing is one line, and zooming out stops at the whole world', (tester) async {
    SeaData.use(data);
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildLbTheme(LbPalette.day, desktop: true), home: const P2pTool(useKeypad: false)));
    await tester.pumpAndSettle();
    final s = tester.state<P2pState>(find.byType(P2pTool));
    s.choose('Balboa', 'Jurong');
    await tester.pump();
    await tester.runAsync(Coast.load);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byType(RouteMap), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await expectLater(find.byType(RouteMap), matchesGoldenFile('goldens/p2p_map_pacific.png'));
    final map = tester.state<RouteMapState>(find.byType(RouteMap));
    await tester.ensureVisible(find.byType(RouteMap));
    await tester.pumpAndSettle();
    for (var i = 0; i < 12; i++) {
      await tester.tap(find.byTooltip('Zoom out'));
      await tester.pump();
    }
    final width = tester.getSize(find.byType(RouteMap)).width;
    expect(map.scale, closeTo(width / 360, 0.001), reason: 'the world is never smaller than the frame');
    await expectLater(find.byType(RouteMap), matchesGoldenFile('goldens/p2p_map_world.png'));
    await tester.drag(find.byType(RouteMap), const Offset(-500, 0));
    await tester.pump();
    await expectLater(find.byType(RouteMap), matchesGoldenFile('goldens/p2p_map_world_moved.png'));
    expect(tester.takeException(), isNull);
  });
}
