// Worked examples from J. Meeus, Astronomical Algorithms, 2nd ed.
import 'package:core/core.dart';
import 'package:test/test.dart';

/// UT instant whose dynamical time (TD) is [td] (our deltaT for that year).
DateTime fromTd(DateTime td) {
  final y = td.year + (td.month - 0.5) / 12;
  return td.subtract(Duration(microseconds: (deltaT(y) * 1e6).round()));
}

double hms(int h, int mi, double s) => (h + mi / 60 + s / 3600) * 15;
double dms(int d, int mi, double s) => d.sign * (d.abs() + mi / 60 + s / 3600);
const arcsec = 1 / 3600;

void main() {
  test('Ex 12.a: GMST 1987 Apr 10 0h UT = 13h10m46.3668s', () {
    expect(gmst(DateTime.utc(1987, 4, 10)), closeTo(hms(13, 10, 46.3668), 0.001 * 15 / 3600));
  });

  test('Ex 22.a: nutation 1987 Apr 10 0h TD: dPsi -3.788", dEps +9.443", eps 23°26\'36.850"', () {
    final n = nutation(2446895.5);
    expect(n.dPsi * 3600, closeTo(-3.788, 0.05));
    expect(n.dEps * 3600, closeTo(9.443, 0.05));
    expect(n.eps, closeTo(dms(23, 26, 36.850), 0.05 * arcsec));
  });

  test('Ex 25.b: Sun 1992 Oct 13.0 TD: RA 13h13m30.749s, Dec -7°47\'01.74"', () {
    final s = body(Body.sun, fromTd(DateTime.utc(1992, 10, 13)));
    expect(s.ra, closeTo(hms(13, 13, 30.749), 1 * arcsec));
    expect(s.dec, closeTo(-dms(7, 47, 1.74), 1 * arcsec));
  });

  test('Ex 33.a: Venus 1992 Dec 20 0h TD: RA 21h04m41.454s, Dec -18°53\'16.84"', () {
    final v = body(Body.venus, fromTd(DateTime.utc(1992, 12, 20)));
    expect(v.ra, closeTo(hms(21, 4, 41.454), 2 * arcsec));
    expect(v.dec, closeTo(-dms(18, 53, 16.84), 2 * arcsec));
  });

  test('Ex 23.a: theta Persei 2028 Nov 13.19 TD: RA 2h46m14.390s, Dec +49°21\'07.45"', () {
    final dec0 = dms(49, 13, 42.48);
    final p = starPlaceFromCatalogue(
      raDeg: hms(2, 44, 11.986),
      decDeg: dec0,
      pmRaMas: 0.03425 * 15 * 1000 * 0.6528563, // s/yr -> mas/yr x cos dec
      pmDecMas: -89.5,
      utc: fromTd(DateTime.utc(2028, 11, 13, 4, 33, 36)),
    );
    expect(p.ra, closeTo(hms(2, 46, 14.390), 1.5 * arcsec));
    expect(p.dec, closeTo(dms(49, 21, 7.45), 1.5 * arcsec));
  });

  test('Ex 47.a: Moon 1992 Apr 12 0h TD: lambda 133.162655, beta -3.229126, 368,409.7 km; RA 134.688470, Dec +13.768368', () {
    final e = moonEcliptic(2448724.5);
    expect(e.lam, closeTo(133.162655, 12 * arcsec));
    expect(e.bet, closeTo(-3.229126, 6 * arcsec));
    expect(e.km, closeTo(368409.7, 15));
    final a = moon(fromTd(DateTime.utc(1992, 4, 12)));
    expect(a.ra, closeTo(134.688470, 15 * arcsec));
    expect(a.dec, closeTo(13.768368, 8 * arcsec));
    expect(a.horizontalParallax, closeTo(0.991990 * 60, 0.01)); // pi = 0.991990 deg
  });

  test('Moon phases: full Moon 2026 Dec 24 01:28 UT, new Moon 2026 Dec 9 00:52 UT (almanac times)', () {
    final full = nextMoonPhase(DateTime.utc(2026, 12, 10), 180);
    expect(full.difference(DateTime.utc(2026, 12, 24, 1, 28)).inMinutes.abs(), lessThan(8));
    final nw = nextMoonPhase(DateTime.utc(2026, 12, 1), 0);
    expect(nw.difference(DateTime.utc(2026, 12, 9, 0, 52)).inMinutes.abs(), lessThan(8));
    expect(moonIllumination(full), closeTo(1, 1e-3));
  });

  test('all 58 stars load; Polaris near the pole; Sirius SHA about 258.5°', () {
    expect(navStars.length, 58);
    final now = DateTime.utc(2026, 12, 1);
    expect(starPlace(starByName('Polaris')!, now).dec, greaterThan(89.3));
    expect(starPlace(starByName('Sirius')!, now).sha, closeTo(258.5, 0.3));
  });
}
