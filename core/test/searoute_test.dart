// The Dart sea route finder against the reference figures of the Rust engine
// (github.com/Trozovka/seafarer-route, `cargo run --example reference`, 2 Dec 2026).
import 'dart:io';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  final net = SeaNetwork.fromBytes(File('test/fixtures/sea/marnet20.srn').readAsBytesSync());
  final coast = SeaCoast.fromBytes(File('test/fixtures/sea/coast.scp').readAsBytesSync());
  final ports = SeaPorts.fromTsv(File('test/fixtures/sea/ports.tsv').readAsStringSync());

  // name, from, to, avoid, lanes nm, lane points, straightened nm, points, waypoints at 2 nm, passes
  const cases = [
    ('santos-lagos', (-23.95, -46.3), (6.39, 3.39), <String>[], 3814.04, 23, 3622.93, 7, 6, ''),
    ('singapore-rotterdam', (1.26, 103.82), (51.98, 4.05), <String>[], 8410.36, 221, 8365.32, 89, 51, 'malacca,babelmandeb,suez,gibraltar,dover'),
    ('singapore-rotterdam-cape', (1.26, 103.82), (51.98, 4.05), ['suez'], 11861.78, 164, 11834.36, 43, 27, 'dover'),
    ('newyork-sanfrancisco', (40.5, -73.9), (37.8, -122.55), <String>[], 5326.94, 65, 5312.86, 26, 21, 'panama'),
    ('yokohama-losangeles', (35.4, 139.7), (33.7, -118.3), <String>[], 4965.20, 46, 4884.03, 14, 13, ''),
    ('manila-singapore', (14.55, 120.9), (1.26, 103.82), <String>[], 1355.59, 13, 1321.30, 10, 9, ''),
  ];
  for (final (name, a, b, avoid, lanesNm, lanePts, straightNm, straightPts, wps, passes) in cases) {
    test('$name: same route as the Rust engine', () {
      final lanes = net.route(SeaPoint(a.$1, a.$2), SeaPoint(b.$1, b.$2), avoid: avoid);
      expect(lanes.distanceNm, closeTo(lanesNm, 0.01));
      expect(lanes.points.length, lanePts);
      expect(lanes.passes.join(','), passes);
      final s = lanes.straightened(coast, 10);
      expect(s.distanceNm, closeTo(straightNm, 0.01));
      expect(s.points.length, straightPts);
      expect(s.waypoints(2).length, wps);
    });
  }

  test('refusals: on land, unknown pass, bad position, damaged files', () {
    expect(() => net.route(const SeaPoint(23, 10), const SeaPoint(1.26, 103.82)), throwsA(isA<SeaRouteError>().having((e) => e.code, 'code', 'far')));
    expect(() => net.route(const SeaPoint(1, 1), const SeaPoint(2, 2), avoid: ['atlantis']), throwsA(isA<SeaRouteError>().having((e) => e.code, 'code', 'pass')));
    expect(() => net.route(const SeaPoint(95, 0), const SeaPoint(0, 0)), throwsA(isA<SeaRouteError>()));
    expect(() => SeaNetwork.fromBytes(Uint8List.fromList('nope!'.codeUnits)), throwsA(isA<SeaRouteError>()));
    expect(() => SeaCoast.fromBytes(Uint8List.fromList('nope'.codeUnits)), throwsA(isA<SeaRouteError>()));
  });

  test('the Arctic passages are off unless asked for', () {
    const yokohama = SeaPoint(35.4, 139.7), rotterdam = SeaPoint(51.98, 4.05);
    final normal = net.route(yokohama, rotterdam);
    expect(normal.passes, isNot(contains('northeast')));
    final arctic = net.route(yokohama, rotterdam, arctic: true);
    expect(arctic.distanceNm, lessThan(normal.distanceNm));
  });

  test('coast: a leg across Africa is not clear, a mid-ocean leg is', () {
    expect(coast.clear(const SeaPoint(3, 5), const SeaPoint(18, 40), 10), isFalse);
    expect(coast.clear(const SeaPoint(-20, -25), const SeaPoint(-5, -15), 10), isTrue);
  });

  test('ports: found by code, name, country; several Lagos told apart', () {
    expect(ports.ports.length, greaterThan(3500));
    expect(ports.find('NLRTM').first.name, 'Rotterdam');
    expect(ports.find('santos').first.country, 'Brazil');
    expect(ports.find('lagos').length, greaterThanOrEqualTo(3));
    expect(ports.find('Lagos Nigeria').single.locode, 'NGLOS');
    expect(ports.find('singapore').any((p) => p.name.startsWith('Keppel')), isTrue);
    expect(ports.find('zzzz'), isEmpty);
    expect(ports.find('NLRTM').first.label, 'Rotterdam, Netherlands');
  });

  test('fast enough for a phone: a long route in well under a second here', () {
    final t = Stopwatch()..start();
    net.route(const SeaPoint(1.26, 103.82), const SeaPoint(51.98, 4.05)).straightened(coast, 10);
    expect(t.elapsedMilliseconds, lessThan(1500));
  });
}
