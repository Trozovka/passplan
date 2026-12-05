import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  group('current (Bowditch 908)', () {
    test('Ex 1: 080° 10 kn, current 140° 2 kn: made good 089°, 11.2 kn', () {
      final g = madeGood(const Vec(80, 10), const Vec(140, 2));
      // Bowditch answers here are graphical (plotted): +-0.5° and +-0.1 kn
      expect(g.dir, closeTo(89, 0.5));
      expect(g.speed, closeTo(11.2, 0.1));
    });
    test('Ex 2: make good 095° at 12 kn, current 170° 2.5 kn: steer 083.5°, 12.4 kn made good', () {
      final r = courseToSteer(95, 12, const Vec(170, 2.5))!;
      expect(r.steer, closeTo(83.5, 0.3));
      expect(r.speedMadeGood, closeTo(12.4, 0.1));
    });
    test('Ex 3: make good 265° at 15 kn, current 185° 3 kn: steer 276°, speed 14.8', () {
      final r = courseAndSpeedToUse(265, 15, const Vec(185, 3));
      expect(r.dir, closeTo(276, 0.6)); // graphical answer
      expect(r.speed, closeTo(14.8, 0.1));
    });
    test('current stronger than the ship across the track: impossible', () {
      expect(courseToSteer(0, 2, const Vec(90, 3)), isNull);
    });
  });

  test('true wind: head wind 20 kn apparent at 15 kn ship speed = 5 kn true from ahead', () {
    final w = trueWind(heading: 0, shipSpeed: 15, relative: 0, apparentSpeed: 20);
    expect(w.dirFrom, closeTo(0, 1e-6));
    expect(w.speed, closeTo(5, 1e-9));
    // true wind from the south 10 kn, ship east 10 kn: apparent 14.1 kn, 45° on the starboard bow
    final b = trueWind(heading: 90, shipSpeed: 10, relative: 45, apparentSpeed: 10 * 1.4142135623730951);
    expect(b.dirFrom, closeTo(180, 1e-6)); // from the south
    expect(b.speed, closeTo(10, 1e-9));
  });

  group('radar CPA', () {
    test('stationary target dead ahead closes to CPA 0 at range / speed', () {
      final c = cpaFromTarget(bearing: 0, range: 6, target: const Vec(0, 0), own: const Vec(0, 12));
      expect(c.cpa, closeTo(0, 1e-9));
      expect(c.tcpaHours, closeTo(0.5, 1e-9));
    });
    test('two plots: target on steady bearing = collision course, target true motion recovered', () {
      // own 000° 10 kn; target crossing from starboard 270° 10 kn, bearing 045 steady
      final c = cpaFromPlots(b1: 45, r1: 8, b2: 45, r2: 8 - 10 * 1.4142135623730951 * 6 / 60, minutes: 6, own: const Vec(0, 10));
      expect(c.cpa, closeTo(0, 1e-6));
      expect(c.target.dir, closeTo(270, 1e-6));
      expect(c.target.speed, closeTo(10, 1e-6));
    });
    test('passing clear astern: CPA = perpendicular distance', () {
      final c = cpaFromTarget(bearing: 90, range: 5, target: const Vec(180, 10), own: const Vec(0, 0.0001));
      expect(c.cpa, closeTo(5, 0.01));
    });
  });

  test('squat and UKC (Barrass simplified)', () {
    expect(squat(cb: 0.8, speed: 10), closeTo(0.8, 1e-12));
    expect(squat(cb: 0.8, speed: 10, confined: true), closeTo(1.6, 1e-12));
    expect(ukc(chartedDepth: 14, tide: 1.2, draft: 13.1, squat: 0.8), closeTo(1.3, 1e-12));
    final v = maxSpeedForUkc(cb: 0.8, chartedDepth: 14, tide: 1.2, draft: 13.1, requiredUkc: 1.3);
    expect(squat(cb: 0.8, speed: v), closeTo(0.8, 1e-9));
  });

  test('anchoring', () {
    final c = chainForScope(depth: 20, hawseAboveWater: 7.5, ratio: 5);
    expect(c.metres, closeTo(137.5, 1e-9));
    expect(c.shackles, closeTo(5, 1e-9));
    expect(swingingRadius(chainLength: 137.5, depth: 20, hawseAboveWater: 7.5, loa: 190), closeTo(134.7 + 190, 0.1));
  });

  test('ETA and speed required', () {
    final d = DateTime(2026, 12, 1, 8);
    expect(eta(d, 240, 12), DateTime(2026, 12, 2, 4));
    expect(speedRequired(d, DateTime(2026, 12, 2, 8), 300), closeTo(12.5, 1e-12));
  });
}
