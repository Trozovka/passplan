/// The sailings (Bowditch ch. 12): great circle, Mercator (rhumb line),
/// plane and parallel sailing, dead reckoning.
/// Signs: latitude + N, longitude + E, degrees. Courses true, 000-360.
/// Distances in nautical miles; great circle on the sphere (1' = 1 nm, as in
/// Bowditch); meridional parts on the WGS-84 spheroid.
library;

import 'dart:math' as m;

const _rad = m.pi / 180;
double _r(double d) => d * _rad;
double _d(double r) => r / _rad;
double norm360(double a) => (a % 360 + 360) % 360;

/// Difference of longitude from 1 to 2, -180..+180 (+ = easterly).
double dLong(double lon1, double lon2) {
  var d = (lon2 - lon1) % 360;
  if (d > 180) d -= 360;
  if (d < -180) d += 360;
  return d;
}

double normLon(double lon) {
  var l = (lon + 180) % 360;
  if (l < 0) l += 360;
  return l - 180;
}

class Position {
  final double lat, lon;
  const Position(this.lat, this.lon);
  @override
  String toString() => '${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)}';
}

// ------------------------------------------------------------ great circle

class GreatCircle {
  final double distance; // nm
  final double initialCourse, finalCourse; // ° true
  final Position? vertex; // nearer vertex ahead or behind; null if the track is a meridian
  const GreatCircle(this.distance, this.initialCourse, this.finalCourse, this.vertex);
}

GreatCircle greatCircle(Position a, Position b) {
  final l1 = _r(a.lat), l2 = _r(b.lat), dlo = _r(dLong(a.lon, b.lon));
  final cosD = (m.sin(l1) * m.sin(l2) + m.cos(l1) * m.cos(l2) * m.cos(dlo)).clamp(-1.0, 1.0);
  final dRad = m.acos(cosD);
  final c1 = norm360(_d(m.atan2(m.sin(dlo) * m.cos(l2), m.cos(l1) * m.sin(l2) - m.sin(l1) * m.cos(l2) * m.cos(dlo))));
  // final course = reverse of the initial course from 2 to 1
  final back = norm360(_d(m.atan2(m.sin(-dlo) * m.cos(l1), m.cos(l2) * m.sin(l1) - m.sin(l2) * m.cos(l1) * m.cos(dlo))));
  final c2 = norm360(back + 180);
  return GreatCircle(_d(dRad) * 60, c1, c2, vertexOf(a, c1));
}

/// Vertex of the great circle leaving [a] on [course]: the highest-latitude
/// point of that great circle, on the side the ship is heading towards
/// (northern vertex when the course has a northerly component).
/// Found as the point of the track's plane nearest the pole.
Position? vertexOf(Position a, double course) {
  final p1 = _vec(a);
  final p2 = _vec(gcDestination(a, course, 5400)); // 90° along the track
  final n = _cross(p1, p2);
  final nl = _len(n);
  if (nl < 1e-12) return null;
  final nn = [n[0] / nl, n[1] / nl, n[2] / nl];
  // north pole projected onto the track's plane
  final v = [-nn[2] * nn[0], -nn[2] * nn[1], 1 - nn[2] * nn[2]];
  final vl = _len(v);
  if (vl < 1e-12) return null; // the track is the equator
  var lat = _d(m.asin((v[2] / vl).clamp(-1.0, 1.0)));
  var lon = _d(m.atan2(v[1], v[0]));
  final c = m.cos(_r(course));
  final south = c.abs() < 1e-9 ? a.lat < 0 : c < 0;
  if (south) {
    lat = -lat;
    lon = normLon(lon + 180);
  }
  if (lat.abs() > 89.999999) return null; // the track is a meridian
  return Position(lat, normLon(lon));
}

List<double> _vec(Position p) {
  final la = _r(p.lat), lo = _r(p.lon);
  return [m.cos(la) * m.cos(lo), m.cos(la) * m.sin(lo), m.sin(la)];
}

List<double> _cross(List<double> a, List<double> b) =>
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
double _len(List<double> v) => m.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);

/// Point reached after [distance] nm from [a] on initial great-circle [course].
Position gcDestination(Position a, double course, double distance) {
  final l1 = _r(a.lat), c = _r(course), d = _r(distance / 60);
  final l2 = m.asin(m.sin(l1) * m.cos(d) + m.cos(l1) * m.sin(d) * m.cos(c));
  final dlo = m.atan2(m.sin(c) * m.sin(d) * m.cos(l1), m.cos(d) - m.sin(l1) * m.sin(l2));
  return Position(_d(l2), normLon(a.lon + _d(dlo)));
}

/// Waypoints every [step] nm along the great circle (first and last included).
List<Position> gcWaypoints(Position a, Position b, double step) {
  final g = greatCircle(a, b);
  final n = (g.distance / step).ceil().clamp(1, 10000);
  return [for (var i = 0; i <= n; i++) i == n ? b : gcDestination(a, g.initialCourse, g.distance * i / n)];
}

/// Waypoints at whole-degree longitude steps (the traditional way), using the
/// vertex: tan Lx = cos DLovx tan Lv (Bowditch 1208).
List<Position> gcWaypointsByLongitude(Position a, Position b, double everyDegrees) {
  final g = greatCircle(a, b);
  final v = g.vertex;
  final total = dLong(a.lon, b.lon);
  if (v == null || total.abs() < 1e-9) return [a, b];
  final out = <Position>[a];
  final sgn = total.sign;
  var lon = (a.lon / everyDegrees).floorToDouble() * everyDegrees;
  if (sgn > 0) lon += everyDegrees;
  while (true) {
    final d = dLong(a.lon, lon);
    if (d * sgn <= 0 || d.abs() >= total.abs()) break;
    final dlovx = _r(dLong(v.lon, lon));
    out.add(Position(_d(m.atan(m.cos(dlovx) * m.tan(_r(v.lat)))), normLon(lon)));
    lon += sgn * everyDegrees;
  }
  out.add(b);
  return out;
}

/// Composite great circle: great circles to and from a limiting latitude,
/// with a parallel-sailing leg along it (Bowditch 1210). Returns the legs and
/// total distance; if the plain great circle stays within the limit, it is used.
class Composite {
  final List<Position> points; // departure, (vertex 1, vertex 2,) destination
  final double distance;
  const Composite(this.points, this.distance);
}

Composite compositeGreatCircle(Position a, Position b, double limitLat) {
  final g = greatCircle(a, b);
  final lim = limitLat.abs();
  final vtx = g.vertex;
  bool vertexBetween() {
    if (vtx == null) return false;
    final t = dLong(a.lon, b.lon), dv = dLong(a.lon, vtx.lon);
    return dv * t > 0 && dv.abs() < t.abs();
  }

  if (vtx == null || vtx.lat.abs() <= lim || !vertexBetween()) return Composite([a, b], g.distance);
  final s = vtx.lat.sign;
  final lr = _r(lim);
  // from a, the great circle with its vertex on the limit: cos(DLo) = tan La / tan Llim
  double dloToVertex(Position p) => _d(m.acos((m.tan(_r(p.lat * s)) / m.tan(lr)).clamp(-1.0, 1.0)));
  final dir = dLong(a.lon, b.lon).sign;
  final v1 = Position(lim * s, normLon(a.lon + dir * dloToVertex(a)));
  final v2 = Position(lim * s, normLon(b.lon - dir * dloToVertex(b)));
  final leg1 = greatCircle(a, v1).distance;
  final leg3 = greatCircle(v2, b).distance;
  final par = (dLong(v1.lon, v2.lon) * 60 * m.cos(lr)).abs();
  return Composite([a, v1, v2, b], leg1 + par + leg3);
}

// ------------------------------------------------------------ Mercator / rhumb line

const _e2 = 0.00669437999014; // WGS-84
final _e = m.sqrt(_e2);

/// Meridional parts (minutes of arc), WGS-84 spheroid.
double meridionalParts(double lat) {
  final p = _r(lat);
  double atanh(double x) => 0.5 * m.log((1 + x) / (1 - x));
  return _d(atanh(m.sin(p)) - _e * atanh(_e * m.sin(p))) * 60;
}

class Rhumb {
  final double course, distance; // ° true, nm
  const Rhumb(this.course, this.distance);
}

Rhumb rhumbLine(Position a, Position b) {
  final dlat = (b.lat - a.lat) * 60; // minutes = nm
  final dlo = dLong(a.lon, b.lon) * 60;
  final dmp = meridionalParts(b.lat) - meridionalParts(a.lat);
  if (dlat.abs() < 1e-9) {
    // parallel sailing
    final dep = dlo * m.cos(_r(a.lat));
    return Rhumb(dlo >= 0 ? 90 : 270, dep.abs());
  }
  final c = m.atan2(dlo, dmp);
  return Rhumb(norm360(_d(c)), (dlat / m.cos(c)).abs());
}

/// Dead reckoning by Mercator sailing: position after [distance] nm on [course].
Position rhumbDestination(Position a, double course, double distance) {
  final c = _r(course);
  final dlat = distance * m.cos(c) / 60; // degrees
  final lat2 = a.lat + dlat;
  double dlo;
  if (dlat.abs() < 1e-10) {
    dlo = distance * m.sin(c) / m.cos(_r(a.lat)) / 60;
  } else {
    dlo = (meridionalParts(lat2) - meridionalParts(a.lat)) * m.tan(c) / 60;
  }
  return Position(lat2, normLon(a.lon + dlo));
}

// ------------------------------------------------------------ plane sailing / traverse

/// Difference of latitude (nm, + N) and departure (nm, + E) for a course and distance.
({double dLat, double departure}) planeSailing(double course, double distance) =>
    (dLat: distance * m.cos(_r(course)), departure: distance * m.sin(_r(course)));

/// Course and distance made good over several legs (traverse sailing).
Rhumb traverse(List<({double course, double distance})> legs) {
  var n = 0.0, e = 0.0;
  for (final l in legs) {
    final p = planeSailing(l.course, l.distance);
    n += p.dLat;
    e += p.departure;
  }
  return Rhumb(norm360(_d(m.atan2(e, n))), m.sqrt(n * n + e * e));
}

// ------------------------------------------------------------ time, speed, distance

/// Hours for [distance] nm at [speed] knots.
double steamingHours(double distance, double speed) => distance / speed;
