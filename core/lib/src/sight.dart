/// Celestial navigation: sextant altitude corrections, sight reduction
/// (intercept method), fixes from lines of position, noon and Polaris
/// latitude, rising/setting and twilight, compass error by azimuth and
/// amplitude, and identifying an unknown star. Bowditch ch. 15, 19.
library;

import 'dart:math' as m;

import 'almanac.dart';
import 'sailings.dart' show Position, norm360, normLon;
import 'stars_data.dart';

const _rad = m.pi / 180;
double _s(double d) => m.sin(d * _rad);
double _c(double d) => m.cos(d * _rad);

// ------------------------------------------------------------ altitude corrections

/// Dip of the sea horizon (arc minutes) for height of eye in metres.
double dip(double heightOfEyeM) => 1.76 * m.sqrt(heightOfEyeM);

/// Mean refraction (arc minutes) at apparent altitude [ha] degrees, corrected
/// for temperature (°C) and pressure (hPa) (Bennett; as the Nautical Almanac).
double refraction(double ha, {double tempC = 10, double pressureHpa = 1010}) {
  final r0 = 1 / m.tan((ha + 7.31 / (ha + 4.4)) * _rad);
  return r0 * (pressureHpa / 1010) * (283 / (273 + tempC));
}

enum Limb { lower, upper, centre }

class AltitudeCorrection {
  final double ha, ho; // degrees
  final double dipMin, refractionMin, semiDiameterMin, parallaxMin, indexMin;
  const AltitudeCorrection(this.ha, this.ho, this.dipMin, this.refractionMin, this.semiDiameterMin, this.parallaxMin, this.indexMin);
}

/// Sextant altitude to observed altitude. [indexError] in minutes, + when
/// the sextant reads too high (so it is subtracted).
AltitudeCorrection correctAltitude({
  required double hs,
  required double heightOfEyeM,
  double indexError = 0,
  double semiDiameterMin = 0,
  double horizontalParallaxMin = 0,
  Limb limb = Limb.centre,
  double tempC = 10,
  double pressureHpa = 1010,
  bool artificialHorizon = false,
}) {
  final d = artificialHorizon ? 0.0 : dip(heightOfEyeM);
  final ha = hs - indexError / 60 - d / 60;
  final r = refraction(ha, tempC: tempC, pressureHpa: pressureHpa);
  final sd = switch (limb) { Limb.lower => semiDiameterMin, Limb.upper => -semiDiameterMin, Limb.centre => 0.0 };
  final pa = horizontalParallaxMin * _c(ha);
  final ho = ha + (-r + sd + pa) / 60;
  return AltitudeCorrection(ha, ho, d, r, sd, pa, indexError);
}

// ------------------------------------------------------------ sight reduction

class Reduction {
  final double hc, zn; // degrees
  final double lha; // degrees
  const Reduction(this.hc, this.zn, this.lha);
}

/// Computed altitude and true azimuth of a body with [gha] and [dec] from [ap].
Reduction reduce({required Position ap, required double gha, required double dec}) {
  final lha = norm360(gha + ap.lon);
  final l = ap.lat;
  final sinHc = _s(l) * _s(dec) + _c(l) * _c(dec) * _c(lha);
  final hc = m.asin(sinHc.clamp(-1.0, 1.0)) / _rad;
  final zn = norm360(m.atan2(-_c(dec) * _s(lha), _s(dec) * _c(l) - _c(dec) * _s(l) * _c(lha)) / _rad);
  return Reduction(hc, zn, lha);
}

/// A line of position: assumed position, azimuth and intercept (nm, + towards).
class Lop {
  final Position ap;
  final double zn, intercept;
  const Lop(this.ap, this.zn, this.intercept);
}

Lop lineOfPosition({required Position ap, required double ho, required double gha, required double dec}) {
  final r = reduce(ap: ap, gha: gha, dec: dec);
  return Lop(ap, r.zn, (ho - r.hc) * 60);
}

/// Fix from two or more lines of position (least squares on the local plane,
/// iterated). Returns the position and the size of the "cocked hat" (nm, rms).
({Position fix, double spreadNm}) fixFromLops(List<Lop> lops) {
  if (lops.length < 2) throw ArgumentError('Need two or more lines of position.');
  var p = lops.first.ap;
  double rms = 0;
  for (var iter = 0; iter < 5; iter++) {
    var a11 = 0.0, a12 = 0.0, a22 = 0.0, b1 = 0.0, b2 = 0.0;
    final res = <double>[];
    for (final l in lops) {
      // the LOP: points X with (X - P_ap) . u = intercept, u = unit vector of Zn
      final ue = _s(l.zn), un = _c(l.zn);
      final de = (normLon(p.lon - l.ap.lon)) * 60 * _c(p.lat), dn = (p.lat - l.ap.lat) * 60;
      final r = l.intercept - (de * ue + dn * un);
      res.add(r);
      a11 += ue * ue;
      a12 += ue * un;
      a22 += un * un;
      b1 += ue * r;
      b2 += un * r;
    }
    final det = a11 * a22 - a12 * a12;
    if (det.abs() < 1e-9) throw ArgumentError('The lines of position are parallel.');
    final xe = (b1 * a22 - b2 * a12) / det, xn = (a11 * b2 - a12 * b1) / det;
    p = Position(p.lat + xn / 60, normLon(p.lon + xe / 60 / _c(p.lat)));
    rms = m.sqrt(res.fold<double>(0, (s, r) => s + r * r) / res.length);
    if (xe.abs() + xn.abs() < 1e-4) break;
  }
  return (fix: p, spreadNm: rms);
}

/// Advance (or retire) a line of position by the ship's run.
Lop advanceLop(Lop l, double course, double distanceNm) {
  final dlat = distanceNm * _c(course) / 60;
  final dlon = distanceNm * _s(course) / 60 / _c(l.ap.lat);
  return Lop(Position(l.ap.lat + dlat, normLon(l.ap.lon + dlon)), l.zn, l.intercept);
}

// ------------------------------------------------------------ latitude

/// Latitude by meridian altitude. [bodyBearsSouth] when the body is on the
/// meridian to the south of the observer (most usual in north latitudes).
double latitudeByMeridian({required double ho, required double dec, required bool bodyBearsSouth}) {
  final zd = 90 - ho;
  return bodyBearsSouth ? dec + zd : dec - zd;
}

/// Latitude by Polaris: solved exactly from the observed altitude and
/// Polaris' place at the time of the sight (no tables needed).
double latitudeByPolaris({required double ho, required DateTime utc, required double lon}) {
  final p = starPlace(starByName('Polaris')!, utc);
  final lha = norm360(p.gha + lon);
  var lat = ho; // first guess
  for (var i = 0; i < 20; i++) {
    final f = _s(lat) * _s(p.dec) + _c(lat) * _c(p.dec) * _c(lha) - _s(ho);
    final df = (_c(lat) * _s(p.dec) - _s(lat) * _c(p.dec) * _c(lha)) * _rad;
    final step = f / df;
    lat -= step;
    if (step.abs() < 1e-10) break;
  }
  return lat;
}

/// Time (UT) of the body's upper meridian passage at a longitude, near [day].
DateTime meridianPassage({required DateTime day, required double lon, Body body = Body.sun}) {
  var t = DateTime.utc(day.year, day.month, day.day, 12).subtract(Duration(seconds: (lon / 15 * 3600).round()));
  for (var i = 0; i < 4; i++) {
    final b = bodyPlace(body, t);
    var lha = norm360(b.gha + lon);
    if (lha > 180) lha -= 360;
    t = t.subtract(Duration(milliseconds: (lha / 360.9856 * 86400000).round()));
  }
  return t;
}

Apparent bodyPlace(Body b, DateTime utc) => body(b, utc);

// ------------------------------------------------------------ rising, setting, twilight

enum SunEvent { sunrise, sunset, civilDawn, civilDusk, nauticalDawn, nauticalDusk, astronomicalDawn, astronomicalDusk }

/// UT of a Sun event at a position on a day (null if it does not happen,
/// e.g. midnight sun). Sunrise/sunset = upper limb on the visible horizon
/// at sea level: centre at -50'.
DateTime? sunEvent(SunEvent e, DateTime day, Position p) {
  final h0 = switch (e) {
    SunEvent.sunrise || SunEvent.sunset => -50 / 60,
    SunEvent.civilDawn || SunEvent.civilDusk => -6.0,
    SunEvent.nauticalDawn || SunEvent.nauticalDusk => -12.0,
    SunEvent.astronomicalDawn || SunEvent.astronomicalDusk => -18.0,
  };
  final rising = e == SunEvent.sunrise || e == SunEvent.civilDawn || e == SunEvent.nauticalDawn || e == SunEvent.astronomicalDawn;
  final transit = meridianPassage(day: day, lon: p.lon);
  var t = transit;
  for (var i = 0; i < 6; i++) {
    final s = body(Body.sun, t);
    final cosH = (_s(h0) - _s(p.lat) * _s(s.dec)) / (_c(p.lat) * _c(s.dec));
    if (cosH.abs() > 1) return null;
    final h = m.acos(cosH) / _rad; // hour angle at the event
    final lhaNow = norm360(s.gha + p.lon);
    final target = rising ? 360 - h : h;
    var diff = target - lhaNow;
    if (diff > 180) diff -= 360;
    if (diff < -180) diff += 360;
    t = t.add(Duration(milliseconds: (diff / 360.9856 * 86400000).round()));
  }
  return t;
}

// ------------------------------------------------------------ compass error

/// True azimuth of the Sun (or a planet) at a time and position.
double azimuthNow(Body b, DateTime utc, Position p) {
  final a = body(b, utc);
  return reduce(ap: p, gha: a.gha, dec: a.dec).zn;
}

/// True azimuth of a star at a time and position.
double starAzimuthNow(StarData s, DateTime utc, Position p) {
  final a = starPlace(s, utc);
  return reduce(ap: p, gha: a.gha, dec: a.dec).zn;
}

/// Amplitude of a body on the celestial horizon (Bowditch 1503):
/// sin A = sin dec / cos lat. Returns the true bearing for rising or setting.
double amplitudeBearing({required double dec, required double lat, required bool rising}) {
  final a = m.asin((_s(dec) / _c(lat)).clamp(-1.0, 1.0)) / _rad; // + north of E/W
  return rising ? norm360(90 - a) : norm360(270 + a);
}

/// Compass (gyro) error: true minus observed; + when the compass reads low (error east... use the sign
/// convention: positive = compass reads too low, apply + to compass to get true).
double compassError({required double trueBearing, required double observedBearing}) {
  var e = trueBearing - observedBearing;
  if (e > 180) e -= 360;
  if (e < -180) e += 360;
  return e;
}

// ------------------------------------------------------------ star identification

class StarCandidate {
  final String name;
  final double separation; // degrees between the computed place and the body
  const StarCandidate(this.name, this.separation);
}

/// Which navigational star or planet was observed at altitude [ho] and true
/// bearing [zn] from position [p] at [utc]? Best matches first.
List<StarCandidate> identifyStar({required double ho, required double zn, required DateTime utc, required Position p}) {
  final l = p.lat;
  final sinDec = _s(l) * _s(ho) + _c(l) * _c(ho) * _c(zn);
  final dec = m.asin(sinDec.clamp(-1.0, 1.0)) / _rad;
  var lha = m.atan2(-_s(zn) * _c(ho) * _c(l), _s(ho) - _s(l) * sinDec) / _rad;
  lha = norm360(lha);
  final gha = norm360(lha - p.lon);
  double sep(double g, double d) {
    final c = _s(dec) * _s(d) + _c(dec) * _c(d) * _c(g - gha);
    return m.acos(c.clamp(-1.0, 1.0)) / _rad;
  }

  final out = <StarCandidate>[
    for (final s in navStars)
      () {
        final a = starPlace(s, utc);
        return StarCandidate(s.name, sep(a.gha, a.dec));
      }(),
    for (final b in [Body.venus, Body.mars, Body.jupiter, Body.saturn])
      () {
        final a = body(b, utc);
        return StarCandidate(b.name[0].toUpperCase() + b.name.substring(1), sep(a.gha, a.dec));
      }(),
  ]..sort((a, b) => a.separation.compareTo(b.separation));
  return out.take(3).toList();
}

// ------------------------------------------------------------ Moon rise and set

/// Moonrise and moonset (UT) that fall within the 24 hours starting at [from].
/// The Moon moves fast, so the altitude is followed through the day and each
/// crossing of the horizon refined. Upper limb on the sea horizon:
/// altitude of centre = 0.7275 x HP - 34' (Meeus ch. 15).
({List<DateTime> rises, List<DateTime> sets}) moonRiseSet(DateTime from, Position p) {
  double f(DateTime t) {
    final a = moon(t);
    final alt = reduce(ap: p, gha: a.gha, dec: a.dec).hc;
    return alt - (0.7275 * a.horizontalParallax - 34) / 60;
  }

  final rises = <DateTime>[], sets = <DateTime>[];
  const step = Duration(minutes: 10);
  var t0 = from.toUtc(), y0 = f(t0);
  for (var i = 0; i < 144; i++) {
    final t1 = t0.add(step), y1 = f(t1);
    if ((y0 < 0) != (y1 < 0)) {
      var a = t0, b = t1, ya = y0;
      for (var k = 0; k < 14; k++) {
        final mid = a.add(Duration(microseconds: b.difference(a).inMicroseconds ~/ 2));
        final ym = f(mid);
        if ((ya < 0) != (ym < 0)) {
          b = mid;
        } else {
          a = mid;
          ya = ym;
        }
      }
      (y0 < 0 ? rises : sets).add(a);
    }
    t0 = t1;
    y0 = y1;
  }
  return (rises: rises, sets: sets);
}
