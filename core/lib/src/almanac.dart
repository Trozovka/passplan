/// A nautical almanac computed on the spot: GHA and declination of the Sun,
/// Venus, Mars, Jupiter, Saturn and the 57 navigational stars + Polaris, and
/// GHA Aries. Methods: J. Meeus, Astronomical Algorithms (2nd ed.):
/// VSOP87 planetary theory (ch. 32), FK5 correction, IAU 1980 nutation
/// (main terms, ch. 22), annual aberration (ch. 23), rigorous precession
/// (ch. 21), sidereal time (ch. 12). Accuracy well inside the 0.1' of the
/// printed almanac for the years this app will be used.
library;

import 'dart:math' as m;

import 'moon_data.dart';
import 'stars_data.dart';
import 'vsop87_data.dart';

const _rad = m.pi / 180;
const _arcsec = _rad / 3600;
double _n360(double a) => (a % 360 + 360) % 360;

// ------------------------------------------------------------ time

double julianDay(DateTime utc) => utc.toUtc().millisecondsSinceEpoch / 86400000.0 + 2440587.5;

/// TT - UT in seconds. Observed values hover near 69 s through the 2020s
/// (it affects only the Moon noticeably; Sun and stars by under 0.01').
double deltaT(double year) {
  if (year >= 2015 && year <= 2035) return 69.2;
  final t = year - 2000;
  return 62.92 + 0.32217 * t + 0.005589 * t * t;
}

double _jde(DateTime utc) {
  final jd = julianDay(utc);
  final year = 2000 + (jd - 2451545) / 365.25;
  return jd + deltaT(year) / 86400;
}

// ------------------------------------------------------------ nutation, obliquity

class Nutation {
  final double dPsi, dEps; // degrees
  final double eps0, eps; // mean and true obliquity, degrees
  const Nutation(this.dPsi, this.dEps, this.eps0, this.eps);
}

// [D, M, M', F, Omega, psi a, psi b, eps c, eps d]  (0.0001")
const _nut = <List<double>>[
  [0, 0, 0, 0, 1, -171996, -174.2, 92025, 8.9],
  [-2, 0, 0, 2, 2, -13187, -1.6, 5736, -3.1],
  [0, 0, 0, 2, 2, -2274, -0.2, 977, -0.5],
  [0, 0, 0, 0, 2, 2062, 0.2, -895, 0.5],
  [0, 1, 0, 0, 0, 1426, -3.4, 54, -0.1],
  [0, 0, 1, 0, 0, 712, 0.1, -7, 0],
  [-2, 1, 0, 2, 2, -517, 1.2, 224, -0.6],
  [0, 0, 0, 2, 1, -386, -0.4, 200, 0],
  [0, 0, 1, 2, 2, -301, 0, 129, -0.1],
  [-2, -1, 0, 2, 2, 217, -0.5, -95, 0.3],
  [-2, 0, 1, 0, 0, -158, 0, 0, 0],
  [-2, 0, 0, 2, 1, 129, 0.1, -70, 0],
  [0, 0, -1, 2, 2, 123, 0, -53, 0],
  [2, 0, 0, 0, 0, 63, 0, 0, 0],
  [0, 0, 1, 0, 1, 63, 0.1, -33, 0],
  [2, 0, -1, 2, 2, -59, 0, 26, 0],
  [0, 0, -1, 0, 1, -58, -0.1, 32, 0],
  [0, 0, 1, 2, 1, -51, 0, 27, 0],
  [-2, 0, 2, 0, 0, 48, 0, 0, 0],
  [0, 0, -2, 2, 1, 46, 0, -24, 0],
  [2, 0, 0, 2, 2, -38, 0, 16, 0],
  [0, 0, 2, 2, 2, -31, 0, 13, 0],
  [0, 0, 2, 0, 0, 29, 0, 0, 0],
  [-2, 0, 1, 2, 2, 29, 0, -12, 0],
  [0, 0, 0, 2, 0, 26, 0, 0, 0],
];

Nutation nutation(double jde) {
  final t = (jde - 2451545) / 36525;
  final d = 297.85036 + 445267.111480 * t - 0.0019142 * t * t + t * t * t / 189474;
  final mm = 357.52772 + 35999.050340 * t - 0.0001603 * t * t - t * t * t / 300000;
  final mp = 134.96298 + 477198.867398 * t + 0.0086972 * t * t + t * t * t / 56250;
  final f = 93.27191 + 483202.017538 * t - 0.0036825 * t * t + t * t * t / 327270;
  final om = 125.04452 - 1934.136261 * t + 0.0020708 * t * t + t * t * t / 450000;
  var psi = 0.0, eps = 0.0;
  for (final r in _nut) {
    final arg = (r[0] * d + r[1] * mm + r[2] * mp + r[3] * f + r[4] * om) * _rad;
    psi += (r[5] + r[6] * t) * m.sin(arg);
    eps += (r[7] + r[8] * t) * m.cos(arg);
  }
  final dPsi = psi * 0.0001 / 3600, dEps = eps * 0.0001 / 3600;
  final eps0 = 23 + 26 / 60 + (21.448 - 46.8150 * t - 0.00059 * t * t + 0.001813 * t * t * t) / 3600;
  return Nutation(dPsi, dEps, eps0, eps0 + dEps);
}

// ------------------------------------------------------------ sidereal time

/// Greenwich mean sidereal time (degrees) for a UT instant.
double gmst(DateTime utc) {
  final jd = julianDay(utc);
  final t = (jd - 2451545) / 36525;
  return _n360(280.46061837 + 360.98564736629 * (jd - 2451545) + 0.000387933 * t * t - t * t * t / 38710000);
}

/// Greenwich apparent sidereal time = GHA Aries (degrees).
double ghaAries(DateTime utc) {
  final n = nutation(_jde(utc));
  return _n360(gmst(utc) + n.dPsi * m.cos(n.eps * _rad));
}

// ------------------------------------------------------------ VSOP87

double _series(List<List<double>> powers, double tau) {
  var sum = 0.0, tp = 1.0;
  for (final s in powers) {
    var v = 0.0;
    for (var i = 0; i < s.length; i += 3) {
      v += s[i] * m.cos(s[i + 1] + s[i + 2] * tau);
    }
    sum += v * tp;
    tp *= tau;
  }
  return sum;
}

/// Heliocentric ecliptic longitude, latitude (radians) and radius (au) of date.
({double l, double b, double r}) _helio(List<List<List<double>>> p, double jde) {
  final tau = (jde - 2451545) / 365250;
  return (l: _series(p[0], tau), b: _series(p[1], tau), r: _series(p[2], tau));
}

enum Body { sun, venus, mars, jupiter, saturn }

const _tables = {
  Body.venus: vsop_venus,
  Body.mars: vsop_mars,
  Body.jupiter: vsop_jupiter,
  Body.saturn: vsop_saturn,
};

const _semiDiameterAt1au = {
  Body.sun: 959.63,
  Body.venus: 8.41,
  Body.mars: 4.68,
  Body.jupiter: 98.44,
  Body.saturn: 82.73,
};

/// Apparent place of a body for an observer at the Earth's centre.
class Apparent {
  final double ra, dec; // degrees (RA in degrees, 0-360)
  final double distance; // au
  final double gha; // degrees
  final double sha; // 360 - RA
  final double semiDiameter; // arc minutes
  final double horizontalParallax; // arc minutes
  const Apparent(this.ra, this.dec, this.distance, this.gha, this.semiDiameter, this.horizontalParallax) : sha = (360 - ra) % 360;
}

({double ra, double dec}) _eclToEq(double lam, double bet, double eps) {
  final l = lam * _rad, b = bet * _rad, e = eps * _rad;
  final ra = m.atan2(m.sin(l) * m.cos(e) - m.tan(b) * m.sin(e), m.cos(l));
  final dec = m.asin(m.sin(b) * m.cos(e) + m.cos(b) * m.sin(e) * m.sin(l));
  return (ra: _n360(ra / _rad), dec: dec / _rad);
}

/// FK5 correction to VSOP87 longitudes/latitudes (degrees in, degrees out).
({double lam, double bet}) _fk5(double lam, double bet, double t) {
  final lp = (lam - 1.397 * t - 0.00031 * t * t) * _rad;
  final dl = (-0.09033 + 0.03916 * (m.cos(lp) + m.sin(lp)) * m.tan(bet * _rad)) / 3600;
  final db = 0.03916 * (m.cos(lp) - m.sin(lp)) / 3600;
  return (lam: lam + dl, bet: bet + db);
}

/// Apparent geocentric place of the Sun or a planet at a UT instant.
Apparent body(Body b, DateTime utc) {
  final jde = _jde(utc);
  final t = (jde - 2451545) / 36525;
  final nu = nutation(jde);
  final e0 = _helio(vsop_earth, jde);
  double lam, bet, dist;
  if (b == Body.sun) {
    lam = _n360(e0.l / _rad + 180);
    bet = -e0.b / _rad;
    dist = e0.r;
    final f = _fk5(lam, bet, t);
    lam = f.lam + nu.dPsi - 20.4898 / 3600 / dist; // nutation + aberration
    bet = f.bet;
  } else {
    // light-time: planet where it was when the light left it
    var tau = 0.0;
    double x = 0, y = 0, z = 0;
    for (var i = 0; i < 3; i++) {
      final p = _helio(_tables[b]!, jde - tau);
      x = p.r * m.cos(p.b) * m.cos(p.l) - e0.r * m.cos(e0.b) * m.cos(e0.l);
      y = p.r * m.cos(p.b) * m.sin(p.l) - e0.r * m.cos(e0.b) * m.sin(e0.l);
      z = p.r * m.sin(p.b) - e0.r * m.sin(e0.b);
      dist = m.sqrt(x * x + y * y + z * z);
      tau = 0.0057755183 * dist;
    }
    dist = m.sqrt(x * x + y * y + z * z);
    lam = _n360(m.atan2(y, x) / _rad);
    bet = m.atan2(z, m.sqrt(x * x + y * y)) / _rad;
    final f = _fk5(lam, bet, t);
    lam = f.lam;
    bet = f.bet;
    // annual aberration (Meeus 23.2)
    const k = 20.49552;
    final sun = (e0.l / _rad + 180) * _rad;
    final ecc = 0.016708634 - 0.000042037 * t;
    final pi = (102.93735 + 1.71946 * t) * _rad;
    final lr = lam * _rad, br = bet * _rad;
    lam += (-k * m.cos(sun - lr) + ecc * k * m.cos(pi - lr)) / m.cos(br) / 3600;
    bet += -k * m.sin(br) * (m.sin(sun - lr) - ecc * m.sin(pi - lr)) / 3600;
    lam += nu.dPsi;
  }
  final eq = _eclToEq(lam, bet, nu.eps);
  final gha = _n360(ghaAries(utc) - eq.ra);
  return Apparent(eq.ra, eq.dec, dist, gha, _semiDiameterAt1au[b]! / dist / 60, 8.794 / dist / 60);
}

// ------------------------------------------------------------ stars

/// Apparent place of a star from its J2000.0 catalogue place (Meeus ch. 21, 23).
Apparent starPlace(StarData s, DateTime utc) => _starApparent(s.raHours * 15, s.decDeg, s.pmRa, s.pmDec, utc);

Apparent _starApparent(double ra0, double dec0, double pmRaMas, double pmDecMas, DateTime utc) {
  final jde = _jde(utc);
  final years = (jde - 2451545) / 365.25;
  // proper motion (pmRA is pmRA x cos dec, mas/yr)
  var a = ra0 + pmRaMas / 3.6e6 * years / m.cos(dec0 * _rad);
  var d = dec0 + pmDecMas / 3.6e6 * years;
  // precession J2000 -> date
  final t = (jde - 2451545) / 36525;
  final zeta = (2306.2181 * t + 0.30188 * t * t + 0.017998 * t * t * t) * _arcsec;
  final z = (2306.2181 * t + 1.09468 * t * t + 0.018203 * t * t * t) * _arcsec;
  final theta = (2004.3109 * t - 0.42665 * t * t - 0.041833 * t * t * t) * _arcsec;
  final ar = a * _rad, dr = d * _rad;
  final aa = m.cos(dr) * m.sin(ar + zeta);
  final bb = m.cos(theta) * m.cos(dr) * m.cos(ar + zeta) - m.sin(theta) * m.sin(dr);
  final cc = m.sin(theta) * m.cos(dr) * m.cos(ar + zeta) + m.cos(theta) * m.sin(dr);
  a = _n360((m.atan2(aa, bb) + z) / _rad);
  d = m.asin(cc.clamp(-1.0, 1.0)) / _rad;
  // nutation (Meeus 23.1)
  final nu = nutation(jde);
  final e = nu.eps * _rad, al = a * _rad, de = d * _rad;
  final dPsi = nu.dPsi, dEps = nu.dEps;
  var dA = (m.cos(e) + m.sin(e) * m.sin(al) * m.tan(de)) * dPsi - m.cos(al) * m.tan(de) * dEps;
  var dD = m.sin(e) * m.cos(al) * dPsi + m.sin(al) * dEps;
  // annual aberration (Meeus 23.3), Sun's true longitude from VSOP87
  const k = 20.49552 / 3600;
  final e0 = _helio(vsop_earth, jde);
  final sun = (e0.l / _rad + 180) * _rad;
  final ecc = 0.016708634 - 0.000042037 * t;
  final pi = (102.93735 + 1.71946 * t) * _rad;
  dA += -k * (m.cos(al) * m.cos(sun) * m.cos(e) + m.sin(al) * m.sin(sun)) / m.cos(de) +
      ecc * k * (m.cos(al) * m.cos(pi) * m.cos(e) + m.sin(al) * m.sin(pi)) / m.cos(de);
  dD += -k * (m.cos(sun) * m.cos(e) * (m.tan(e) * m.cos(de) - m.sin(al) * m.sin(de)) + m.cos(al) * m.sin(de) * m.sin(sun)) +
      ecc * k * (m.cos(pi) * m.cos(e) * (m.tan(e) * m.cos(de) - m.sin(al) * m.sin(de)) + m.cos(al) * m.sin(de) * m.sin(pi));
  a = _n360(a + dA);
  d = d + dD;
  return Apparent(a, d, double.infinity, _n360(ghaAries(utc) - a), 0, 0);
}

/// For tests against published examples: apparent place of any star.
Apparent starPlaceFromCatalogue({required double raDeg, required double decDeg, required double pmRaMas, required double pmDecMas, required DateTime utc}) =>
    _starApparent(raDeg, decDeg, pmRaMas, pmDecMas, utc);

StarData? starByName(String name) {
  final n = name.toLowerCase();
  for (final s in navStars) {
    if (s.name.toLowerCase() == n) return s;
  }
  return null;
}

// ------------------------------------------------------------ Moon

double _poly(double t, List<double> c) {
  var v = 0.0, p = 1.0;
  for (final x in c) {
    v += x * p;
    p *= t;
  }
  return v;
}

/// Geocentric ecliptic place of the Moon (mean equinox of date): longitude and
/// latitude in degrees, distance in km. ELP 2000-82B main problem plus the
/// planetary and flattening terms of Meeus ch. 47.
({double lam, double bet, double km}) moonEcliptic(double jde) {
  final t = (jde - 2451545) / 36525;
  final lp = _poly(t, [218.3164477, 481267.88123421, -0.0015786, 1 / 538841, -1 / 65194000]);
  final d = _poly(t, [297.8501921, 445267.1114034, -0.0018819, 1 / 545868, -1 / 113065000]) * _rad;
  final ms = _poly(t, [357.5291092, 35999.0502909, -0.0001536, 1 / 24490000]) * _rad;
  final mm = _poly(t, [134.9633964, 477198.8675055, 0.0087414, 1 / 69699, -1 / 14712000]) * _rad;
  final f = _poly(t, [93.2720950, 483202.0175233, -0.0036539, -1 / 3526000, 1 / 863310000]) * _rad;
  final e = 1 - 0.002516 * t - 0.0000074 * t * t;
  double sum(List<double> tab, bool sine) {
    var v = 0.0;
    for (var i = 0; i < tab.length; i += 5) {
      final arg = tab[i] * d + tab[i + 1] * ms + tab[i + 2] * mm + tab[i + 3] * f;
      final k = tab[i + 1].abs();
      final ef = k == 1 ? e : (k == 2 ? e * e : 1.0);
      v += tab[i + 4] * ef * (sine ? m.sin(arg) : m.cos(arg));
    }
    return v;
  }

  final a1 = (119.75 + 131.849 * t) * _rad, a2 = (53.09 + 479264.290 * t) * _rad, a3 = (313.45 + 481266.484 * t) * _rad;
  final lpr = lp * _rad;
  final sl = sum(elpLongitude, true) / 3600 + (3958 * m.sin(a1) + 1962 * m.sin(lpr - f) + 318 * m.sin(a2)) / 1e6;
  final sb = sum(elpLatitude, true) / 3600 +
      (-2235 * m.sin(lpr) + 382 * m.sin(a3) + 175 * m.sin(a1 - f) + 175 * m.sin(a1 + f) + 127 * m.sin(lpr - mm) - 115 * m.sin(lpr + mm)) / 1e6;
  return (lam: _n360(lp + sl), bet: sb, km: sum(elpDistance, false));
}

/// Apparent geocentric place of the Moon at a UT instant, with its
/// semi-diameter and horizontal parallax (arc minutes).
Apparent moon(DateTime utc) {
  final jde = _jde(utc);
  final nu = nutation(jde);
  final e = moonEcliptic(jde);
  final eq = _eclToEq(e.lam + nu.dPsi, e.bet, nu.eps);
  final hp = m.asin(6378.14 / e.km) / _rad * 60;
  return Apparent(eq.ra, eq.dec, e.km / 149597870.7, _n360(ghaAries(utc) - eq.ra), 0.2725 * hp, hp);
}

/// Phase angle of the Moon: 0 = new, 90 = first quarter, 180 = full, 270 = last quarter.
double moonPhaseAngle(DateTime utc) {
  final jde = _jde(utc);
  final e0 = _helio(vsop_earth, jde);
  return _n360(moonEcliptic(jde).lam - (e0.l / _rad + 180));
}

/// Fraction of the Moon's disc that is lit (0..1).
double moonIllumination(DateTime utc) => (1 - m.cos(moonPhaseAngle(utc) * _rad)) / 2;

/// The next time (UT) after [from] the Moon reaches [phase] (0, 90, 180, 270).
DateTime nextMoonPhase(DateTime from, double phase) {
  double diff(DateTime t) {
    var x = _n360(moonPhaseAngle(t) - phase);
    if (x > 180) x -= 360;
    return x;
  }

  var t = from.toUtc();
  // step until the phase is just ahead, then refine
  var ahead = _n360(phase - moonPhaseAngle(t));
  t = t.add(Duration(seconds: (ahead / 360 * 29.530588 * 86400).round()));
  for (var i = 0; i < 8; i++) {
    t = t.subtract(Duration(seconds: (diff(t) / 360 * 29.530588 * 86400).round()));
  }
  return t;
}
