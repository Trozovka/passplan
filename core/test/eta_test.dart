import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  test('240 nm at 12 kn from 30 Nov 17:23 = 1 Dec 13:23, passage 20 h', () {
    final e = arrival(distance: 240, speed: 12, departureLocal: DateTime(2026, 11, 30, 17, 23));
    expect(e.hours, 20);
    expect(e.etaLocal, DateTime.utc(2026, 12, 1, 13, 23));
  });
  test('zones: leave Manila (UTC+8) 08:00, 1,200 nm at 12 kn, arrive Singapore time (UTC+8) and in UTC+7', () {
    final a = arrival(distance: 1200, speed: 12, departureLocal: DateTime(2026, 12, 1, 8), departureZone: 480, arrivalZone: 480);
    expect(a.etaLocal, DateTime.utc(2026, 12, 5, 12));
    expect(a.etaUtc, DateTime.utc(2026, 12, 5, 4));
    final b = arrival(distance: 1200, speed: 12, departureLocal: DateTime(2026, 12, 1, 8), departureZone: 480, arrivalZone: 420);
    expect(b.etaLocal, DateTime.utc(2026, 12, 5, 11)); // one hour earlier on the clock
    expect(zoneName(330), 'UTC+05:30');
    expect(zoneName(-210), 'UTC-03:30');
    expect(worldZones.contains(345), isTrue);
  });
  test('required speed across zones; impossible arrival gives null', () {
    final v = requiredSpeed(distance: 1200, departureLocal: DateTime(2026, 12, 1, 8), departureZone: 480, arrivalLocal: DateTime(2026, 12, 5, 11), arrivalZone: 420);
    expect(v, closeTo(12, 1e-9));
    expect(requiredSpeed(distance: 100, departureLocal: DateTime(2026, 12, 2), arrivalLocal: DateTime(2026, 12, 1)), isNull);
  });
  test('scenarios: slower is later, a delay adds its hours', () {
    final s = scenarios(distance: 240, baseSpeed: 12, speeds: [10, 12, 14], departureLocal: DateTime(2026, 11, 30, 17, 23), delayHours: 3);
    expect(s[0].differenceHours, closeTo(24 + 3 - 20, 1e-9));
    expect(s[1].differenceHours, closeTo(3, 1e-9));
    expect(s[2].differenceHours, closeTo(240 / 14 + 3 - 20, 1e-9)); // faster, but the delay still makes it later
  });
  test('progress: 1,000 nm at 12.5 kn planned; after 24 h with 720 nm to go the ship is 1.6 h behind', () {
    final dep = DateTime.utc(2026, 12, 1);
    final p = progress(totalDistance: 1000, plannedSpeed: 12.5, departureUtc: dep, nowUtc: dep.add(const Duration(hours: 24)), remaining: 720);
    expect(p.distanceMade, 280);
    expect(p.averageSpeed, closeTo(280 / 24, 1e-9));
    expect(p.aheadHours, closeTo((700 - 720) / 12.5, 1e-9));
    expect(p.planned.hours, 80);
    expect(p.speedToKeepPlan, closeTo(720 / 56, 1e-9));
    expect(p.etaAtAverageSpeed.etaUtc.isAfter(p.planned.etaUtc), isTrue);
  });
}
