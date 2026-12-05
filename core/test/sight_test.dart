// Bowditch 1906 (Deneb, 09 Mar 2016 08:58:27 UT) and checks of the methods.
import 'package:core/core.dart';
import 'package:test/test.dart';

double dm(num d, double mi) => d.sign * (d.abs() + mi / 60);

void main() {
  final t = DateTime.utc(2016, 3, 9, 8, 58, 27);

  test('almanac: GHA Aries 302°05.8\', Deneb SHA 49°30.5\' Dec N45°20.2\' (Nautical Almanac)', () {
    expect(ghaAries(t), closeTo(dm(287, 26.6) + dm(14, 39.2), 0.12 / 60));
    final d = starPlace(starByName('Deneb')!, t);
    expect(d.sha, closeTo(dm(49, 30.5), 0.12 / 60));
    expect(d.dec, closeTo(dm(45, 20.2), 0.12 / 60));
  });

  test('corrections: 68 ft eye, IC +0.2 (on the arc), star at 50°: dip -8.0\', refraction -0.8\'', () {
    final c = correctAltitude(hs: dm(50, 34.4), heightOfEyeM: 68 * 0.3048, indexError: -0.2);
    expect(c.dipMin, closeTo(8.0, 0.06));
    expect(c.refractionMin, closeTo(0.8, 0.06));
    expect(c.ho, closeTo(dm(50, 25.8), 0.15 / 60));
  });

  test('reduction at AP 39N 045°36.3\'W: LHA 306°, Hc 50°14.1\', Zn 063.3°', () {
    final r = reduce(ap: Position(39, -dm(45, 36.3)), gha: dm(351, 36.3), dec: dm(45, 20.2));
    expect(r.lha, closeTo(306, 1e-9));
    // Pub. 229 with first-difference interpolation only (the example skips the
    // second difference); the exact spherical value is 50°14.25'.
    expect(r.hc, closeTo(dm(50, 14.1), 0.2 / 60));
    // Bowditch takes Z from the table at the whole degree of declination (45°):
    final tab = reduce(ap: Position(39, -dm(45, 36.3)), gha: dm(351, 36.3), dec: 45);
    expect(tab.hc, closeTo(dm(50, 10.5), 0.05 / 60)); // tabulated Hc 50°10.5'
    expect(tab.zn, closeTo(63.3, 0.05)); // tabulated Z 063.3°
  });

  test('fix: LOPs made from a known position cross at that position', () {
    const truth = Position(39.1, -45.4);
    final lops = [
      for (final s in ['Deneb', 'Antares', 'Alkaid'])
        () {
          final a = starPlace(starByName(s)!, t);
          final ho = reduce(ap: truth, gha: a.gha, dec: a.dec).hc;
          return lineOfPosition(ap: Position(39, -dm(45, 36.3)), ho: ho, gha: a.gha, dec: a.dec);
        }(),
    ];
    final f = fixFromLops(lops);
    expect(f.fix.lat, closeTo(truth.lat, 0.5 / 60)); // flat-plane LOPs: within 0.5'
    expect(f.fix.lon, closeTo(truth.lon, 0.7 / 60));
  });

  test('noon latitude and Polaris latitude', () {
    expect(latitudeByMeridian(ho: 60, dec: 10, bodyBearsSouth: true), 40);
    // Polaris altitude computed for 35N exactly gives back 35N
    final p = starPlace(starByName('Polaris')!, t);
    final ho = reduce(ap: const Position(35, -45), gha: p.gha, dec: p.dec).hc;
    expect(latitudeByPolaris(ho: ho, utc: t, lon: -45), closeTo(35, 1e-6));
  });

  test('sunrise and sunset at the equator on an equinox: about 12 h apart, Sun at 090 / 270', () {
    const p = Position(0, 0);
    final rise = sunEvent(SunEvent.sunrise, DateTime.utc(2026, 3, 20), p)!;
    final set = sunEvent(SunEvent.sunset, DateTime.utc(2026, 3, 20), p)!;
    expect(set.difference(rise).inMinutes, closeTo(12 * 60 + 7, 3));
    expect(azimuthNow(Body.sun, rise, p), closeTo(90, 0.5));
    expect(sunEvent(SunEvent.sunrise, DateTime.utc(2026, 6, 21), const Position(75, 0)), isNull); // midnight sun
  });

  test('amplitude: dec 20N at lat 40N rises at 063.4°', () {
    expect(amplitudeBearing(dec: 20, lat: 40, rising: true), closeTo(90 - 26.51, 0.05));
    expect(compassError(trueBearing: 2, observedBearing: 358), 4);
  });

  test('star identification finds the star that was observed', () {
    const p = Position(39, -45.4);
    final a = starPlace(starByName('Antares')!, t);
    final r = reduce(ap: p, gha: a.gha, dec: a.dec);
    final c = identifyStar(ho: r.hc + 0.3, zn: r.zn + 1.5, utc: t, p: p);
    expect(c.first.name, 'Antares');
  });
}
