/// WGS-84 distances, as an ECDIS computes them: rhumb lines on the spheroid
/// (meridian arc length and isometric latitude) and geodesics (Vincenty).
/// The classic "1 minute of latitude = 1 mile" sailings are in sailings.dart.
library;

import 'dart:math' as m;

import 'sailings.dart';

const wgsA = 6378137.0;
const wgsF = 1 / 298.257223563;
const _b = wgsA * (1 - wgsF);
const _e2 = wgsF * (2 - wgsF);
const _rad = m.pi / 180;
const _nm = 1852.0;

/// Meridian arc length from the equator to [lat] (metres).
double meridianArc(double lat) {
  final p = lat * _rad;
  const e4 = _e2 * _e2, e6 = e4 * _e2;
  return wgsA *
      ((1 - _e2 / 4 - 3 * e4 / 64 - 5 * e6 / 256) * p -
          (3 * _e2 / 8 + 3 * e4 / 32 + 45 * e6 / 1024) * m.sin(2 * p) +
          (15 * e4 / 256 + 45 * e6 / 1024) * m.sin(4 * p) -
          (35 * e6 / 3072) * m.sin(6 * p));
}

double _isometric(double lat) {
  final p = lat * _rad, e = m.sqrt(_e2);
  return m.log(m.tan(m.pi / 4 + p / 2) * m.pow((1 - e * m.sin(p)) / (1 + e * m.sin(p)), e / 2));
}

/// Rhumb line on WGS-84: course (° true) and distance (nautical miles of 1852 m).
Rhumb rhumbWgs84(Position a, Position b) {
  final dlo = dLong(a.lon, b.lon) * _rad;
  final dpsi = _isometric(b.lat) - _isometric(a.lat);
  final c = m.atan2(dlo, dpsi);
  double dist;
  if ((b.lat - a.lat).abs() < 1e-9) {
    final p = a.lat * _rad;
    final n = wgsA / m.sqrt(1 - _e2 * m.sin(p) * m.sin(p));
    dist = (dlo * n * m.cos(p)).abs();
  } else {
    dist = ((meridianArc(b.lat) - meridianArc(a.lat)) / m.cos(c)).abs();
  }
  return Rhumb(norm360(c / _rad), dist / _nm);
}

/// Geodesic (shortest line on the spheroid) by Vincenty's inverse formula:
/// distance (nm), initial and final course (° true).
({double distance, double initialCourse, double finalCourse}) geodesicWgs84(Position a, Position b) {
  final u1 = m.atan((1 - wgsF) * m.tan(a.lat * _rad)), u2 = m.atan((1 - wgsF) * m.tan(b.lat * _rad));
  final l = dLong(a.lon, b.lon) * _rad;
  var lam = l;
  double sinS = 0, cosS = 1, sig = 0, cos2A = 1, cos2Sm = 0, sinLam = 0, cosLam = 1;
  for (var i = 0; i < 200; i++) {
    sinLam = m.sin(lam);
    cosLam = m.cos(lam);
    final t1 = m.cos(u2) * sinLam, t2 = m.cos(u1) * m.sin(u2) - m.sin(u1) * m.cos(u2) * cosLam;
    sinS = m.sqrt(t1 * t1 + t2 * t2);
    if (sinS == 0) return (distance: 0, initialCourse: 0, finalCourse: 0);
    cosS = m.sin(u1) * m.sin(u2) + m.cos(u1) * m.cos(u2) * cosLam;
    sig = m.atan2(sinS, cosS);
    final sinA = m.cos(u1) * m.cos(u2) * sinLam / sinS;
    cos2A = 1 - sinA * sinA;
    cos2Sm = cos2A == 0 ? 0 : cosS - 2 * m.sin(u1) * m.sin(u2) / cos2A;
    final c = wgsF / 16 * cos2A * (4 + wgsF * (4 - 3 * cos2A));
    final next = l + (1 - c) * wgsF * sinA * (sig + c * sinS * (cos2Sm + c * cosS * (-1 + 2 * cos2Sm * cos2Sm)));
    if ((next - lam).abs() < 1e-13) {
      lam = next;
      break;
    }
    lam = next;
  }
  final uSq = cos2A * (wgsA * wgsA - _b * _b) / (_b * _b);
  final aa = 1 + uSq / 16384 * (4096 + uSq * (-768 + uSq * (320 - 175 * uSq)));
  final bb = uSq / 1024 * (256 + uSq * (-128 + uSq * (74 - 47 * uSq)));
  final dSig = bb * sinS * (cos2Sm + bb / 4 * (cosS * (-1 + 2 * cos2Sm * cos2Sm) - bb / 6 * cos2Sm * (-3 + 4 * sinS * sinS) * (-3 + 4 * cos2Sm * cos2Sm)));
  final s = _b * aa * (sig - dSig);
  final c1 = m.atan2(m.cos(u2) * sinLam, m.cos(u1) * m.sin(u2) - m.sin(u1) * m.cos(u2) * cosLam);
  final c2 = m.atan2(m.cos(u1) * sinLam, -m.sin(u1) * m.cos(u2) + m.cos(u1) * m.sin(u2) * cosLam);
  return (distance: s / _nm, initialCourse: norm360(c1 / _rad), finalCourse: norm360(c2 / _rad));
}
