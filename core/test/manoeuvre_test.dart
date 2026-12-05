import 'dart:math' as m;
import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  test('turn radius and rate of turn: 12 kn at 20 deg/min = 0.573 nm', () {
    // 20 deg/min = 1200 deg/h = 20.944 rad/h; 12 / 20.944 = 0.573 nm
    expect(turnRadius(speed: 12, rot: 20), closeTo(0.573, 0.001));
    expect(rateOfTurn(speed: 12, radius: 0.573), closeTo(20, 0.02));
  });
  test('wheel-over for a 90 degree turn, R 0.5 nm, F 0.1 nm', () {
    final t = planTurn(oldCourse: 000, newCourse: 090, radius: 0.5, headReach: 0.1)!;
    expect(t.toStarboard, isTrue);
    expect(t.wheelOverBeforeWp, closeTo(0.6, 1e-9)); // 0.1 + 0.5 tan 45
    expect(t.wheelOverOffNewTrack, closeTo(0.6, 1e-9)); // 0.1 sin 90 + 0.5 (1 - cos 90)
    expect(t.advance, closeTo(0.6, 1e-9));
    expect(t.transfer, closeTo(0.5, 1e-9));
    expect(t.arc, closeTo(0.5 * m.pi / 2, 1e-9));
  });
  test('wheel-over for a 40 degree turn to port across north', () {
    final t = planTurn(oldCourse: 010, newCourse: 330, radius: 1.0, headReach: 0.12)!;
    expect(t.angle, closeTo(40, 1e-9));
    expect(t.toStarboard, isFalse);
    expect(t.wheelOverBeforeWp, closeTo(0.12 + m.tan(20 * m.pi / 180), 1e-9)); // 0.484
    // the wheel-over point's distance off the new track = distance before WP x sin(angle)
    expect(t.wheelOverOffNewTrack, closeTo(t.wheelOverBeforeWp * m.sin(40 * m.pi / 180), 1e-9));
    expect(planTurn(oldCourse: 90, newCourse: 90, radius: 1), isNull);
  });
  test('stopping estimate scales with displacement and speed squared', () {
    final s = stoppingEstimate(trialDistance: 1.5, trialSpeed: 14, speed: 7, trialDisplacement: 60000, displacement: 30000);
    expect(s.distance, closeTo(1.5 * 0.5 * 0.25, 1e-9));
    expect(s.minutes, closeTo(2 * 0.1875 / 7 * 60, 1e-9));
  });
  test('speed, distance, time', () {
    expect(speedDistanceTime(distance: 240, hours: 20)!.speed, 12);
    expect(speedDistanceTime(speed: 12, hours: 20)!.distance, 240);
    expect(speedDistanceTime(speed: 12, distance: 240)!.hours, 20);
    expect(speedDistanceTime(speed: 12), isNull);
  });
  test('cross-track: 3 nm north of an eastward track on the equator is to port', () {
    final x = crossTrack(latA: 0, lonA: 0, latB: 0, lonB: 2, lat: 3 / 60, lon: 1);
    expect(x.xtd, closeTo(-3, 0.001));
    expect(x.alongFromA, closeTo(60, 0.01));
    expect(x.toGo, closeTo(60, 0.01));
    final y = crossTrack(latA: 0, lonA: 0, latB: 0, lonB: 2, lat: -1.5 / 60, lon: 0.5);
    expect(y.xtd, closeTo(1.5, 0.001)); // south of an eastward track = starboard
  });
  test('course conversion: C 100, dev 3 W, var 10 E gives M 097, T 107', () {
    final c = courses(compass: 100, variation: 10, deviation: -3);
    expect(c.mag, closeTo(97, 1e-9));
    expect(c.t, closeTo(107, 1e-9));
    final b = courses(trueCourse: 107, variation: 10, deviation: -3);
    expect(b.compass, closeTo(100, 1e-9));
    expect(courses(magnetic: 2, variation: -5, deviation: 0).t, closeTo(357, 1e-9));
  });
  test('tide needed: draft 12.0, squat 0.8, UKC 1.5 over 11.4 m charted = 2.9 m', () {
    expect(tideNeeded(draft: 12.0, chartedDepth: 11.4, ukc: 1.5, squat: 0.8), closeTo(2.9, 1e-9));
  });
  test('bow crossing time goes with the bow crossing range', () {
    // own 000 at 10 kn; target 5 nm on the starboard bow (045), course 270 at 15 kn.
    // Relative motion 15 kn west and 10 kn south: she crosses our heading line
    // after 3.5355 / 15 = 0.2357 h, then 3.5355 - 10 x 0.2357 = 1.18 nm ahead.
    final c = cpaFromTarget(bearing: 45, range: 5, target: const Vec(270, 15), own: const Vec(0, 10));
    expect(c.bctHours, closeTo(0.2357, 0.0005));
    expect(c.bcr, closeTo(1.1785, 0.001));
  });
}
