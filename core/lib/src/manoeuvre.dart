/// Turning and stopping sums for passage planning, and small bridge sums.
/// The turn is the constant-radius model used for wheel-over lines on ECDIS;
/// the figures going in must come from the ship's own manoeuvring booklet.
library;

import 'dart:math' as m;

const _rad = m.pi / 180;

/// Radius of turn (nm) for a speed (kn) and a rate of turn (deg/min).
double turnRadius({required double speed, required double rot}) => speed / (rot * m.pi / 3);

/// Rate of turn (deg/min) that gives a radius (nm) at a speed (kn).
double rateOfTurn({required double speed, required double radius}) => speed / (radius * m.pi / 3);

class TurnPlan {
  final double angle; // deg, size of the alteration
  final bool toStarboard;
  final double wheelOverBeforeWp; // nm along the old track, before the waypoint
  final double wheelOverOffNewTrack; // nm, wheel-over point's distance off the new track line
  final double advance; // nm along the old course, from wheel-over to steady on the new course
  final double transfer; // nm at right angles to the old course
  final double arc; // nm sailed on the curve
  const TurnPlan(this.angle, this.toStarboard, this.wheelOverBeforeWp, this.wheelOverOffNewTrack, this.advance, this.transfer, this.arc);
}

/// Wheel-over for an alteration from [oldCourse] to [newCourse] with turn
/// radius [radius] (nm). [headReach] (nm) is the distance the ship runs on
/// after the helm order before she starts to turn (about one ship's length
/// for most ships; take it from the manoeuvring booklet).
///
/// Wheel-over before the waypoint = F + R tan(angle / 2).
/// Distance of the wheel-over point off the new track = F sin(angle) + R (1 - cos(angle)).
/// Advance = F + R sin(angle); transfer = R (1 - cos(angle)).
TurnPlan? planTurn({required double oldCourse, required double newCourse, required double radius, double headReach = 0}) {
  final d = ((newCourse - oldCourse + 540) % 360) - 180; // + starboard
  final a = d.abs();
  if (a < 0.05 || a > 179 || radius <= 0) return null;
  final t = a * _rad;
  return TurnPlan(
    a, d > 0,
    headReach + radius * m.tan(t / 2),
    headReach * m.sin(t) + radius * (1 - m.cos(t)),
    headReach + radius * m.sin(t),
    radius * (1 - m.cos(t)),
    radius * t,
  );
}

/// Crash-stop estimate scaled from the ship's own trial: stopping distance
/// grows with displacement and with the square of the speed.
/// S = S(trial) x (displacement / trial displacement) x (speed / trial speed)^2.
/// Time is taken as 2 S / V (steady loss of speed). An estimate only.
({double distance, double minutes}) stoppingEstimate({
  required double trialDistance, // nm
  required double trialSpeed, // kn
  required double speed, // kn
  double trialDisplacement = 1,
  double displacement = 1,
}) {
  final s = trialDistance * (displacement / trialDisplacement) * m.pow(speed / trialSpeed, 2);
  return (distance: s, minutes: speed <= 0 ? 0 : 2 * s / speed * 60);
}

/// Speed, distance, time: give any two (the third null) and get all three.
({double speed, double distance, double hours})? speedDistanceTime({double? speed, double? distance, double? hours}) {
  if (speed == null && distance != null && hours != null && hours > 0) return (speed: distance / hours, distance: distance, hours: hours);
  if (distance == null && speed != null && hours != null) return (speed: speed, distance: speed * hours, hours: hours);
  if (hours == null && speed != null && distance != null && speed > 0) return (speed: speed, distance: distance, hours: distance / speed);
  return null;
}

/// Cross-track distance of the ship from the great-circle leg A to B.
/// [xtd] nm, + to starboard of the track; [alongFromA] nm made good along the
/// track; [toGo] nm from abeam of the ship to B.
({double xtd, double alongFromA, double toGo, double legDistance}) crossTrack({
  required double latA, required double lonA, required double latB, required double lonB, required double lat, required double lon,
}) {
  double dist(double la1, double lo1, double la2, double lo2) {
    final a = m.pow(m.sin((la2 - la1) * _rad / 2), 2) + m.cos(la1 * _rad) * m.cos(la2 * _rad) * m.pow(m.sin((lo2 - lo1) * _rad / 2), 2);
    return 2 * m.asin(m.min(1.0, m.sqrt(a))); // radians
  }

  double brg(double la1, double lo1, double la2, double lo2) => m.atan2(
      m.sin((lo2 - lo1) * _rad) * m.cos(la2 * _rad),
      m.cos(la1 * _rad) * m.sin(la2 * _rad) - m.sin(la1 * _rad) * m.cos(la2 * _rad) * m.cos((lo2 - lo1) * _rad));
  const nm = 180 * 60 / m.pi; // nm per radian
  final d13 = dist(latA, lonA, lat, lon), leg = dist(latA, lonA, latB, lonB);
  final x = m.asin(m.sin(d13) * m.sin(brg(latA, lonA, lat, lon) - brg(latA, lonA, latB, lonB)));
  var along = m.acos((m.cos(d13) / m.cos(x)).clamp(-1.0, 1.0));
  if (m.cos(brg(latA, lonA, lat, lon) - brg(latA, lonA, latB, lonB)) < 0) along = -along;
  return (xtd: x * nm, alongFromA: along * nm, toGo: (leg - along) * nm, legDistance: leg * nm);
}

/// Course conversion. Easterly variation and deviation are +, westerly -.
/// True = Magnetic + variation; Magnetic = Compass + deviation.
({double t, double mag, double compass}) courses({double? trueCourse, double? magnetic, double? compass, required double variation, required double deviation}) {
  double n(double a) => (a % 360 + 360) % 360;
  final c = compass ?? (magnetic != null ? magnetic - deviation : trueCourse! - variation - deviation);
  return (t: n(c + deviation + variation), mag: n(c + deviation), compass: n(c));
}

/// Height of tide needed (m) to pass over a charted depth with the required
/// under-keel clearance. Negative = enough water even at chart datum.
double tideNeeded({required double draft, required double chartedDepth, required double ukc, double squat = 0, double otherAllowances = 0}) =>
    draft + squat + otherAllowances + ukc - chartedDepth;
