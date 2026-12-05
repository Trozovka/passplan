/// Watchkeeping and ship-handling calculations: current, wind, radar CPA,
/// squat and under-keel clearance, anchoring. Directions true (°), speeds knots.
library;

import 'dart:math' as m;

import 'sailings.dart' show norm360;

const _rad = m.pi / 180;

/// A velocity: direction (° true, towards) and speed (kn).
class Vec {
  final double dir, speed;
  const Vec(this.dir, this.speed);
  double get e => speed * m.sin(dir * _rad);
  double get n => speed * m.cos(dir * _rad);
  factory Vec.en(double e, double n) => Vec(norm360(m.atan2(e, n) / _rad), m.sqrt(e * e + n * n));
  Vec operator +(Vec o) => Vec.en(e + o.e, n + o.n);
  Vec operator -(Vec o) => Vec.en(e - o.e, n - o.n);
}

// ------------------------------------------------------------ current

/// Course and speed made good: own course/speed through the water plus current.
Vec madeGood(Vec ship, Vec current) => ship + current;

/// Course to steer at a given speed to make good [track] through [current];
/// returns the course to steer and the speed made good (Bowditch 908 Ex 2).
/// Null if the current is too strong to make that track.
({double steer, double speedMadeGood})? courseToSteer(double track, double speed, Vec current) {
  // current component across the track must be cancelled
  final cross = current.speed * m.sin((current.dir - track) * _rad);
  if (cross.abs() > speed) return null;
  final along = current.speed * m.cos((current.dir - track) * _rad);
  final shipAlong = m.sqrt(speed * speed - cross * cross);
  final steer = norm360(track - m.asin(cross / speed) / _rad);
  if (shipAlong + along <= 0) return null;
  return (steer: steer, speedMadeGood: shipAlong + along);
}

/// Course to steer and speed to use to make good [track] at [sog] (Bowditch 908 Ex 3).
Vec courseAndSpeedToUse(double track, double sog, Vec current) => Vec(track, sog) - current;

/// Set and drift from the DR to the fix after [hours].
Vec setAndDrift({required double drToFixBearing, required double drToFixDistance, required double hours}) =>
    Vec(drToFixBearing, drToFixDistance / hours);

/// Leeway or current allowance: heading needed so the track is [track] with a
/// drift angle (+ = pushed to starboard).
double headingForDrift(double track, double driftAngle) => norm360(track - driftAngle);

// ------------------------------------------------------------ wind

/// True wind from apparent wind. Wind directions are FROM (as reported);
/// [relative] is the apparent wind's angle off the bow (+ starboard).
({double dirFrom, double speed}) trueWind({required double heading, required double shipSpeed, required double relative, required double apparentSpeed}) {
  // apparent wind blows towards (heading + relative + 180)
  final apparentTo = Vec(norm360(heading + relative + 180), apparentSpeed);
  // true wind = apparent + ship's motion (the wind felt from moving ship is -ship)
  final t = apparentTo + Vec(heading, shipSpeed);
  return (dirFrom: norm360(t.dir + 180), speed: t.speed);
}

// ------------------------------------------------------------ radar / CPA

class Cpa {
  final double cpa; // nm
  final double tcpaHours; // from the second observation; negative = already past
  final double bearingAtCpa; // ° true from own ship
  final Vec target; // target's true course and speed
  final Vec relative; // direction of relative motion and its speed
  final double? bcr; // nm, + ahead (bow crossing range), null if it does not cross ahead
  final double? bctHours; // time to the bow crossing, from the second observation
  const Cpa(this.cpa, this.tcpaHours, this.bearingAtCpa, this.target, this.relative, this.bcr, [this.bctHours]);
}

/// From two radar observations of a target (true bearing, range, minutes apart)
/// and own course and speed: the target's course and speed, CPA and TCPA.
Cpa cpaFromPlots({
  required double b1, required double r1,
  required double b2, required double r2,
  required double minutes,
  required Vec own,
}) {
  final x1 = r1 * m.sin(b1 * _rad), y1 = r1 * m.cos(b1 * _rad);
  final x2 = r2 * m.sin(b2 * _rad), y2 = r2 * m.cos(b2 * _rad);
  final h = minutes / 60;
  final rel = Vec.en((x2 - x1) / h, (y2 - y1) / h);
  return _cpa(x2, y2, rel, rel + own, own);
}

/// From the target's present bearing, range and its true course and speed.
Cpa cpaFromTarget({required double bearing, required double range, required Vec target, required Vec own}) {
  final x = range * m.sin(bearing * _rad), y = range * m.cos(bearing * _rad);
  return _cpa(x, y, target - own, target, own);
}

Cpa _cpa(double x, double y, Vec rel, Vec target, Vec own) {
  final vx = rel.e, vy = rel.n, v2 = vx * vx + vy * vy;
  final t = v2 < 1e-12 ? 0.0 : -(x * vx + y * vy) / v2;
  final cx = x + vx * t, cy = y + vy * t;
  // bow crossing: where the relative track crosses own ship's heading line
  double? bcr, bct;
  final hx = m.sin(own.dir * _rad), hy = m.cos(own.dir * _rad);
  final denom = vx * hy - vy * hx;
  if (denom.abs() > 1e-12) {
    final s = -(x * hy - y * hx) / denom; // hours until crossing the heading line
    if (s > 0) {
      final px = x + vx * s, py = y + vy * s;
      final along = px * hx + py * hy;
      if (along > 0) {
        bcr = along;
        bct = s;
      }
    }
  }
  return Cpa(m.sqrt(cx * cx + cy * cy), t, norm360(m.atan2(cx, cy) / _rad), target, rel, bcr, bct);
}

// ------------------------------------------------------------ squat and UKC

/// Squat (m), Barrass simplified: Cb x V^2 / 100 in open water, Cb x V^2 / 50
/// in a confined channel (blockage high); V in knots through the water.
double squat({required double cb, required double speed, bool confined = false}) =>
    cb * speed * speed / (confined ? 50 : 100);

/// Under-keel clearance (m): charted depth + height of tide - (draft + squat).
double ukc({required double chartedDepth, required double tide, required double draft, required double squat}) =>
    chartedDepth + tide - draft - squat;

/// Highest speed (kn) that keeps at least [requiredUkc] (Barrass simplified).
double maxSpeedForUkc({required double cb, required double chartedDepth, required double tide, required double draft, required double requiredUkc, bool confined = false}) {
  final allowable = chartedDepth + tide - draft - requiredUkc;
  if (allowable <= 0) return 0;
  return m.sqrt(allowable * (confined ? 50 : 100) / cb);
}

// ------------------------------------------------------------ anchoring

/// Chain to veer for a scope ratio (chain length : depth of water at the
/// hawse pipe), in metres and shackles of 27.5 m (15 fathoms).
({double metres, double shackles}) chainForScope({required double depth, required double hawseAboveWater, required double ratio}) {
  final l = (depth + hawseAboveWater) * ratio;
  return (metres: l, shackles: l / 27.5);
}

/// A common rule of thumb for chain length: 39 x sqrt(depth) metres
/// (fair weather, good holding); more in strong wind or poor holding.
double chainRuleOfThumb(double depth) => 39 * m.sqrt(depth);

/// Swinging circle radius (m): horizontal reach of the chain plus the ship's length.
double swingingRadius({required double chainLength, required double depth, required double hawseAboveWater, required double loa}) {
  final vert = depth + hawseAboveWater;
  final horiz = chainLength > vert ? m.sqrt(chainLength * chainLength - vert * vert) : 0.0;
  return horiz + loa;
}

// ------------------------------------------------------------ time, speed, distance

/// Arrival time after [distanceNm] at [speed] knots from [departure].
DateTime eta(DateTime departure, double distanceNm, double speed) =>
    departure.add(Duration(seconds: (distanceNm / speed * 3600).round()));

/// Speed needed to cover [distanceNm] by [arrival].
double speedRequired(DateTime now, DateTime arrival, double distanceNm) =>
    distanceNm / (arrival.difference(now).inSeconds / 3600);
