// Worked examples from Bowditch, The American Practical Navigator (2019), ch. 12.
import 'package:core/core.dart';
import 'package:test/test.dart';

double dm(int d, double min) => d + min / 60;

void main() {
  group('great circle (Bowditch 1208)', () {
    test('Ex 1: 22S 116E to 20S 031E: D 4,693.8 nm, Cn 253°', () {
      final g = greatCircle(const Position(-22, 116), const Position(-20, 31));
      expect(g.distance, closeTo(4693.8, 0.5));
      expect(g.initialCourse, closeTo(253.0, 0.1));
    });
    test('Ex 2: 28N 122W to 24S 151E: D 5,913.1 nm, Cn 247.3°', () {
      final g = greatCircle(const Position(28, -122), const Position(-24, 151));
      expect(g.distance, closeTo(5913.1, 0.5));
      expect(g.initialCourse, closeTo(247.3, 0.1));
    });
    test('vertex: from 28N 125W on N069W, vertex 34°28.9N 164.3W', () {
      final v = vertexOf(const Position(28, -125), 360 - 69)!;
      expect(v.lat, closeTo(dm(34, 28.9), 0.05));
      expect(v.lon, closeTo(-164.3, 0.1));
    });
    test('destination and waypoints end where they should', () {
      const a = Position(35.5, 140), b = Position(37.8, -122.5);
      final w = gcWaypoints(a, b, 300);
      expect(w.last.lat, b.lat);
      final g = greatCircle(a, b);
      final end = gcDestination(a, g.initialCourse, g.distance);
      expect(end.lat, closeTo(b.lat, 1e-6));
      expect(end.lon, closeTo(b.lon, 1e-6));
      for (final p in gcWaypointsByLongitude(a, b, 5)) {
        expect(p.lat, lessThanOrEqualTo(g.vertex!.lat + 1e-9));
      }
    });
    test('composite: never crosses the limiting latitude, and is longer than the plain GC', () {
      const a = Position(35.5, 140), b = Position(37.8, -122.5);
      final c = compositeGreatCircle(a, b, 45);
      expect(c.points.length, 4);
      expect(c.points[1].lat, closeTo(45, 1e-9));
      expect(c.distance, greaterThan(greatCircle(a, b).distance));
    });
  });

  group('Mercator, plane, parallel, traverse sailing (Bowditch 1220)', () {
    test('Cape Town to Ambrose: Cn 310.9°, D 6,811.5 nm', () {
      final r = rhumbLine(Position(-dm(33, 53.3), dm(18, 23.1)), Position(dm(40, 27.1), -dm(73, 49.4)));
      expect(r.course, closeTo(310.9, 0.1));
      expect(r.distance, closeTo(6811.5, 3));
    });
    test('15°03.7N 151°26.8E, 57.4 nm on 035°: 15°50.7N 152°00.7E', () {
      final p = rhumbDestination(Position(dm(15, 3.7), dm(151, 26.8)), 35, 57.4);
      expect(p.lat, closeTo(dm(15, 50.7), 0.1 / 60));
      expect(p.lon, closeTo(dm(152, 0.7), 0.15 / 60));
    });
    test('117.3 nm on 214°: d.lat 97.2 S, departure 65.6 W', () {
      final p = planeSailing(214, 117.3);
      expect(p.dLat, closeTo(-97.2, 0.1));
      expect(p.departure, closeTo(-65.6, 0.1));
    });
    test('173.3 nm S and 98.6 nm E: C 150.4°, D 199.4 nm', () {
      final r = traverse([(course: 180, distance: 173.3), (course: 90, distance: 98.6)]);
      expect(r.course, closeTo(150.4, 0.1));
      expect(r.distance, closeTo(199.4, 0.1));
    });
    test('parallel sailing: 44°36.3N 031°18.3W, 270° at 17 kn for 4.5 h: 033°05.7W', () {
      final p = rhumbDestination(Position(dm(44, 36.3), -dm(31, 18.3)), 270, 17 * 4.5);
      expect(p.lat, closeTo(dm(44, 36.3), 1e-9));
      expect(p.lon, closeTo(-dm(33, 5.7), 0.15 / 60));
    });
  });
}
