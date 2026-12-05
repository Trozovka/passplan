import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:navbook/passage/map_view.dart';
import 'package:navbook/passage/plan.dart';
import 'package:navbook/passage/plan_screens.dart';
import 'package:navbook/passage/sea_data.dart';
import 'package:navbook/services/licence.dart';
import 'package:navbook/tools/p2p.dart';
import 'package:navbook/ui/theme/lb_theme.dart';
import 'package:navbook/ui/theme/tokens.dart';

void main() {
  final data = SeaData(
    SeaNetwork.fromBytes(File('assets/sea/marnet20.srn').readAsBytesSync()),
    SeaCoast.fromBytes(File('assets/sea/coast.scp').readAsBytesSync()),
    SeaPorts.fromTsv(File('assets/sea/ports.tsv').readAsStringSync()),
  );
  setUp(() => SeaData.use(data));

  Future<P2pState> open(WidgetTester tester, {PlanStore? plans, Size size = const Size(1366, 1000)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildLbTheme(LbPalette.dusk, desktop: size.width > 900), home: P2pTool(useKeypad: false, plans: plans)));
    await tester.pumpAndSettle();
    return tester.state<P2pState>(find.byType(P2pTool));
  }

  testWidgets('Santos to Lagos: 3,623 nm by open sea (an ECDIS plan of this passage measured 3,594)', (tester) async {
    final s = await open(tester);
    expect(find.text('Choose the two ports.'), findsOneWidget);
    s.choose('Santos', 'Lagos Nigeria');
    await tester.pump();
    expect(s.from!.label, 'Santos, Brazil');
    expect(s.to!.label, 'Lagos, Nigeria');
    expect(find.text('3,623'), findsOneWidget);
    expect(find.text('By open sea.'), findsOneWidget);
    expect(find.textContaining('Check and move every waypoint on the chart'), findsOneWidget, reason: 'the one warning, beside the plan button');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Singapore to Rotterdam: through Suez, or round the Cape when the Suez tick is taken off; steaming time', (tester) async {
    final s = await open(tester);
    s.choose('SGKEP', 'NLRTM');
    s.tc('spd').text = '12';
    await tester.pump();
    final suez = s.answer.route!;
    expect(suez.passes, contains('suez'));
    expect(find.textContaining('Suez Canal'), findsWidgets);
    expect(find.textContaining('Steaming time at 12.0 kn'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Suez Canal'));
    await tester.pump();
    final cape = s.answer.route!;
    expect(cape.passes, isNot(contains('suez')));
    expect(cape.distanceNm, greaterThan(suez.distanceNm + 3000));
  });

  testWidgets('a port with no sea lane near it gives a plain message, not a crash', (tester) async {
    final s = await open(tester);
    s.set(() {
      s.from = const SeaPort('Nowhere', '', 'Desert', '', SeaPoint(23, 10));
      s.to = data.ports.find('NLRTM').first;
    });
    await tester.pump();
    expect(find.textContaining('No shipping lane near the start'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the plan button needs Pro; with Pro it makes a draft plan with the warning on it', (tester) async {
    late PlanStore plans;
    await tester.runAsync(() async {
      plans = PlanStore();
      await plans.load(dir: await Directory.systemTemp.createTemp('passplan_p2p'));
    });
    final s = await open(tester, plans: plans, size: const Size(1366, 1400));
    s.choose('Santos', 'Lagos Nigeria');
    s.tc('spd').text = '13';
    await tester.pump();
    licence.debugSetPremium(false);
    await tester.pump();
    await tester.tap(find.text('Make a passage plan from this route'));
    await tester.pumpAndSettle();
    expect(plans.plans, isEmpty, reason: 'no plan without Pro');
    Navigator.of(tester.element(find.byType(P2pTool))).popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();
    licence.debugSetPremium(true);
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.text('Make a passage plan from this route'));
      for (var i = 0; i < 40 && plans.plans.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    // Saving the plan writes a file; on a busy machine the editor opens a little later.
    for (var i = 0; i < 30 && find.byType(PlanEditor).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
    }
    expect(plans.plans.length, 1);
    final r = plans.plans.single.route;
    expect(r.name, 'Santos to Lagos');
    expect(r.speed, 13);
    expect(r.waypoints.first.name, 'Santos');
    expect(r.waypoints.last.name, 'Lagos');
    expect(r.waypoints.first.remarks, contains('check every waypoint on the chart'));
    expect(r.waypoints.length, inInclusiveRange(4, 12));
    expect(r.waypoints.any((w) => w.leg == LegType.greatCircle), isTrue, reason: 'long ocean legs are great circles');
    final total = [for (var i = 1; i < r.waypoints.length; i++) r.legTo(i).distance].fold(0.0, (a, b) => a + b);
    expect(total, closeTo(3623, 25), reason: 'the plan measures the same passage on the WGS-84 ellipsoid');
    expect(find.byType(PlanEditor), findsOneWidget);
    licence.debugSetPremium(false);
  });

  testWidgets('the data files packed with the app load and give the same route', (tester) async {
    SeaData.use(null);
    late SeaData packed;
    await tester.runAsync(() async => packed = await SeaData.load());
    expect(packed.ports.ports.length, data.ports.ports.length);
    final r = packed.network.route(const SeaPoint(-23.95, -46.30), const SeaPoint(6.39, 3.39)).straightened(packed.coast, 10);
    expect(r.distanceNm, closeTo(3622.93, 0.01));
  });

  testWidgets('on a phone nothing overflows and the guide is one line', (tester) async {
    final s = await open(tester, size: const Size(390, 844));
    s.choose('Manila', 'SGKEP');
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('How this page works'), findsOneWidget);
    expect(find.textContaining('Type the first letters'), findsNothing);
  });

  test('port names a seafarer types are found: Piraeus, Odessa, typing slips, accents', () {
    String? first(String q) => data.ports.find(q).firstOrNull?.label;
    expect(first('Piraeus'), 'Piraeus, Greece');
    expect(first('piraievs'), 'Piraeus, Greece', reason: 'the name in the World Port Index still works');
    expect(first('Pireaus'), 'Piraeus, Greece', reason: 'two letters swapped');
    expect(first('GRPIR'), 'Piraeus, Greece');
    expect(first('Odessa'), 'Odesa, Ukraine');
    expect(first('Odesa'), 'Odesa, Ukraine');
    expect(first('Göteborg'), 'Gothenburg, Sweden');
    expect(first('Kolkata'), 'Calcutta, India');
    expect(first('Roterdam'), 'Rotterdam, Netherlands', reason: 'one letter missing');
    expect(data.ports.find('Xqzwv'), isEmpty);
    final missing = <String>[];
    for (final n in ['Singapore', 'Rotterdam', 'Shanghai', 'Antwerp', 'Hamburg', 'Los Angeles', 'Long Beach', 'New York', 'Houston', 'Santos', 'Durban', 'Cape Town', 'Lagos', 'Mombasa', 'Jeddah', 'Dubai', 'Fujairah', 'Mumbai', 'Bombay', 'Colombo', 'Chennai', 'Kolkata', 'Chittagong', 'Yangon', 'Bangkok', 'Laem Chabang', 'Ho Chi Minh', 'Saigon', 'Haiphong', 'Hong Kong', 'Kaohsiung', 'Busan', 'Pusan', 'Yokohama', 'Tokyo', 'Kobe', 'Osaka', 'Manila', 'Cebu', 'Davao', 'Subic', 'Batangas', 'Jakarta', 'Surabaya', 'Balikpapan', 'Port Klang', 'Sydney', 'Melbourne', 'Brisbane', 'Fremantle', 'Newcastle', 'Port Hedland', 'Auckland', 'Vancouver', 'Seattle', 'San Francisco', 'Balboa', 'Cristobal', 'Callao', 'Valparaiso', 'Buenos Aires', 'Rio de Janeiro', 'Paranagua', 'Montevideo', 'Havana', 'Kingston', 'New Orleans', 'Savannah', 'Norfolk', 'Baltimore', 'Halifax', 'Montreal', 'Le Havre', 'Dunkirk', 'Zeebrugge', 'Amsterdam', 'Bremerhaven', 'Gdansk', 'Gdynia', 'Klaipeda', 'Riga', 'Tallinn', 'St Petersburg', 'Helsinki', 'Stockholm', 'Gothenburg', 'Copenhagen', 'Oslo', 'Bergen', 'Southampton', 'Felixstowe', 'London', 'Liverpool', 'Dublin', 'Lisbon', 'Algeciras', 'Valencia', 'Barcelona', 'Marseille', 'Genoa', 'Naples', 'Venice', 'Trieste', 'Piraeus', 'Thessaloniki', 'Istanbul', 'Izmir', 'Constanta', 'Odessa', 'Novorossiysk', 'Alexandria', 'Port Said', 'Suez', 'Haifa', 'Beirut', 'Casablanca', 'Dakar', 'Abidjan', 'Tema', 'Luanda', 'Walvis Bay', 'Maputo', 'Dar es Salaam', 'Djibouti', 'Aden', 'Karachi', 'Kandla', 'Qingdao', 'Tianjin', 'Dalian', 'Ningbo', 'Xiamen', 'Guangzhou', 'Shenzhen', 'Incheon', 'Vladivostok', 'Richards Bay', 'Port Elizabeth', 'Tubarao', 'Itaqui', 'Ras Tanura', 'Kuwait', 'Dammam', 'Bandar Abbas', 'Salalah', 'Honolulu', 'Guam', 'Papeete', 'Suva', 'Port Moresby']) {
      if (data.ports.find(n).isEmpty) missing.add(n);
    }
    expect(missing, isEmpty, reason: 'well-known ports that the search does not find');
  });

  testWidgets('Kiel and Corinth have no tick at first; Suez and Panama have; straits are under More passages', (tester) async {
    final s = await open(tester);
    expect(s.avoid, {'kiel', 'corinth'});
    expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Suez Canal')).selected, isTrue);
    expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Panama Canal')).selected, isTrue);
    expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Kiel Canal')).selected, isFalse);
    expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Corinth Canal')).selected, isFalse);
    expect(find.widgetWithText(FilterChip, 'Malacca Strait'), findsNothing, reason: 'folded away until asked for');
    await tester.tap(find.text('More passages'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Malacca Strait')).selected, isTrue);
    expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Dover Strait')).selected, isTrue);
    s.choose('Hamburg', 'Gdansk');
    await tester.pump();
    final skaw = s.answer.route!;
    expect(skaw.passes, isNot(contains('kiel')));
    await tester.tap(find.widgetWithText(FilterChip, 'Kiel Canal'));
    await tester.pump();
    final kiel = s.answer.route!;
    expect(kiel.passes, contains('kiel'));
    expect(kiel.distanceNm, lessThan(skaw.distanceNm - 100));
  });

  testWidgets('speed starts at 12 kn; the slider moves in 0.1 kn steps; time, ETA and fuel follow at once', (tester) async {
    final s = await open(tester, size: const Size(1366, 2400));
    s.choose('SGKEP', 'NLRTM');
    await tester.pump();
    expect(find.text('Speed (optional)'), findsNothing);
    expect(s.speed, 12);
    final nm = s.answer.route!.distanceNm;
    expect(find.textContaining('Steaming time at 12.0 kn'), findsOneWidget);
    expect(find.text(P2pState.daysHours(nm / 12)), findsOneWidget);
    final slider = tester.widget<Slider>(find.byKey(const ValueKey('speed-slider')));
    expect(slider.divisions, 200);
    slider.onChanged!(13.7);
    await tester.pump();
    expect(s.tc('spd').text, '13.7');
    expect(find.textContaining('Steaming time at 13.7 kn'), findsOneWidget);
    expect(find.text(P2pState.daysHours(nm / 13.7)), findsOneWidget);
    s.tc('spd').text = '';
    await tester.pump();
    expect(s.speed, 12, reason: 'an empty speed box counts as 12 kn');
    s.tc('spd').text = '10';
    s.dep.value = DateTime.utc(2026, 12, 3, 8);
    s.tc('fo').text = '24.5';
    s.tc('do').text = '1.2';
    await tester.pump();
    final hours = nm / 10;
    final eta = DateTime.utc(2026, 12, 3, 8).add(Duration(minutes: (hours * 60).round()));
    expect(find.text('3 Dec 2026  08:00'), findsOneWidget);
    expect(find.text('${fmtDayForTest(eta)}  ${eta.hour.toString().padLeft(2, '0')}:${eta.minute.toString().padLeft(2, '0')}'), findsOneWidget);
    expect(find.text(thousands(24.5 * hours / 24)), findsOneWidget);
    expect(find.text(thousands(1.2 * hours / 24)), findsOneWidget);
    expect(P2pState.daysHours(47.6), '2 d 0 h', reason: 'never "1 d 24 h"');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the route list, the map with numbered waypoints and the text route with Copy', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final s = await open(tester, size: const Size(1366, 2400));
    s.choose('Santos', 'Lagos Nigeria');
    await tester.pump();
    final plan = s.draft!;
    expect(find.byType(RouteMap), findsOneWidget);
    expect(tester.widget<RouteMap>(find.byType(RouteMap)).waypoints.length, plan.waypoints.length);
    expect(find.text('Route list (${plan.waypoints.length} waypoints)'), findsOneWidget);
    expect(find.textContaining('Course '), findsNWidgets(plan.waypoints.length - 1));
    final text = s.routeText();
    expect(text, startsWith('Santos, Brazil to Lagos, Nigeria\nDistance 3,623 nm. By open sea.\nSpeed 12.0 kn.'));
    expect(text, contains(' 1  Santos'));
    expect(text, contains('Check every waypoint on the chart.'));
    expect(text.contains('—'), isFalse);
    await tester.tap(find.text('Copy'));
    await tester.pump();
    expect(copied, text);
    expect(find.textContaining('Route copied'), findsOneWidget);
  });

  testWidgets('on a phone a finger on the map moves the map, not the page', (tester) async {
    final s = await open(tester, size: const Size(390, 844));
    s.choose('Manila', 'SGKEP');
    await tester.pump();
    await tester.scrollUntilVisible(find.byType(RouteMap), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    final map = tester.state<RouteMapState>(find.byType(RouteMap));
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    final y0 = map.y0, lon0 = map.lon0, at = page.pixels;
    await tester.drag(find.byType(RouteMap), const Offset(-60, -120));
    await tester.pumpAndSettle();
    expect(page.pixels, at, reason: 'the page stays');
    expect(map.y0, isNot(y0));
    expect(map.lon0, isNot(lon0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('entries saved by 1.5 open with Kiel and Corinth off, and an empty speed becomes 12', (tester) async {
    final s = await open(tester);
    s.loadExtra({'from': 'SGKEP', 'to': 'NLRTM', 'avoid': ['suez'], 'arctic': false});
    await tester.pump();
    expect(s.avoid, {'suez', 'kiel', 'corinth'});
    s.loadExtra({'avoid': <String>[], 'ticks': 2});
    await tester.pump();
    expect(s.avoid, isEmpty, reason: 'a 1.6 entry is taken as saved');
  });
}

String thousands(double v) {
  final t = v.toStringAsFixed(1), i = t.indexOf('.');
  final whole = t.substring(0, i).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
  return whole + t.substring(i);
}

String fmtDayForTest(DateTime t) => '${t.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][t.month - 1]} ${t.year}';
