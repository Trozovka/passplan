/// Noon report and voyage summary; tidal stream rate; small bridge sums.
library;

import 'dart:math' as m;

class NoonInput {
  final DateTime previous, now; // UTC instants of the two noons (clock changes are then automatic)
  final double distanceObserved; // nm over the ground since the previous noon
  final double? pitch, rpm; // propeller pitch (m), average revolutions
  final double? engineDistance; // nm, when taken from the revolution counter instead
  final double fuelUsed, dieselUsed; // t since the previous noon
  final double distanceToGo; // nm from this noon
  const NoonInput({required this.previous, required this.now, required this.distanceObserved, this.pitch, this.rpm, this.engineDistance, this.fuelUsed = 0, this.dieselUsed = 0, this.distanceToGo = 0});
}

class NoonResult {
  final double hours, speed;
  final double? engineDistance, slipPercent;
  final double fuelPerDay, dieselPerDay;
  final DateTime? eta; // at the average speed since the previous noon
  const NoonResult(this.hours, this.speed, this.engineDistance, this.slipPercent, this.fuelPerDay, this.dieselPerDay, this.eta);
}

NoonResult noonReport(NoonInput i) {
  final h = i.now.difference(i.previous).inSeconds / 3600;
  if (h <= 0) throw ArgumentError('This noon must be after the previous noon.');
  final v = i.distanceObserved / h;
  final ed = i.engineDistance ?? ((i.pitch != null && i.rpm != null) ? i.pitch! * i.rpm! * 60 * h / 1852 : null);
  final slip = ed == null || ed == 0 ? null : (ed - i.distanceObserved) / ed * 100;
  final eta = v > 0 && i.distanceToGo > 0 ? i.now.add(Duration(seconds: (i.distanceToGo / v * 3600).round())) : null;
  return NoonResult(h, v, ed, slip, i.fuelUsed / h * 24, i.dieselUsed / h * 24, eta);
}

/// Totals over the voyage so far (or the whole voyage).
({double distance, double hours, double speed, double fuel, double diesel, double? slipPercent}) voyageSummary(List<NoonInput> days) {
  var d = 0.0, h = 0.0, f = 0.0, dz = 0.0, ed = 0.0;
  var allEd = true;
  for (final x in days) {
    final r = noonReport(x);
    d += x.distanceObserved;
    h += r.hours;
    f += x.fuelUsed;
    dz += x.dieselUsed;
    if (r.engineDistance == null) {
      allEd = false;
    } else {
      ed += r.engineDistance!;
    }
  }
  return (distance: d, hours: h, speed: h > 0 ? d / h : 0, fuel: f, diesel: dz, slipPercent: allEd && ed > 0 ? (ed - d) / ed * 100 : null);
}

/// Tidal stream rate for today's range, between the tabulated spring and
/// neap rates (tidal diamond or tidal stream atlas method).
double tidalStreamRate({required double springRate, required double neapRate, required double springRange, required double neapRange, required double todayRange}) =>
    neapRate + (springRate - neapRate) * (todayRange - neapRange) / (springRange - neapRange);

/// Distance to the sea horizon (nm) for a height of eye in metres
/// (Bowditch Table 12: 1.17 x sqrt(height in feet)).
double horizonDistance(double heightM) => 1.169 * m.sqrt(heightM / 0.3048);

/// Geographic range of a light (nm): horizon of the light plus horizon of the eye.
double geographicRange({required double lightHeightM, required double eyeHeightM}) => horizonDistance(lightHeightM) + horizonDistance(eyeHeightM);

/// Distance off by vertical sextant angle (nm): object of known height (m),
/// angle in minutes of arc between its top and the waterline (object within the horizon).
double distanceByVerticalAngle({required double heightM, required double angleMin}) => heightM / m.tan(angleMin / 60 * m.pi / 180) / 1852;

double interpolate(double x, double x1, double y1, double x2, double y2) => y1 + (y2 - y1) * (x - x1) / (x2 - x1);

/// Dew point (°C) from dry-bulb temperature and relative humidity (Magnus formula).
double dewPoint({required double tempC, required double humidityPercent}) {
  const a = 17.62, b = 243.12;
  final g = m.log(humidityPercent / 100) + a * tempC / (b + tempC);
  return b * g / (a - g);
}

/// Relative humidity (%) from dry and wet bulb (psychrometer, ventilated, sea-level pressure).
double humidityFromWetBulb({required double dryC, required double wetC, double pressureHpa = 1013.25}) {
  double es(double t) => 6.112 * m.exp(17.62 * t / (243.12 + t));
  final e = es(wetC) - 0.000662 * pressureHpa * (dryC - wetC);
  return (e / es(dryC) * 100).clamp(0, 100);
}

/// Zone description for a longitude: the hours to ADD to zone time to get UTC
/// (west longitude positive), e.g. 045°W = +3, 120°E = -8.
int zoneDescription(double lon) => (-lon / 15).round();

/// Magnetic compass deviation coefficients from deviations (° , East +) observed
/// on the eight headings N, NE, E, SE, S, SW, W, NW (compass headings).
({double a, double b, double c, double d, double e}) deviationCoefficients(List<double> dev8) {
  if (dev8.length != 8) throw ArgumentError('Give the eight deviations N, NE, E, SE, S, SW, W, NW.');
  final n = dev8[0], ne = dev8[1], e = dev8[2], se = dev8[3], s = dev8[4], sw = dev8[5], w = dev8[6], nw = dev8[7];
  return (a: dev8.reduce((x, y) => x + y) / 8, b: (e - w) / 2, c: (n - s) / 2, d: (ne - se + sw - nw) / 4, e: (n - e + s - w) / 4);
}

/// Deviation on any compass heading from the coefficients:
/// A + B sin h + C cos h + D sin 2h + E cos 2h.
double deviationOn(double heading, ({double a, double b, double c, double d, double e}) k) {
  final h = heading * m.pi / 180;
  return k.a + k.b * m.sin(h) + k.c * m.cos(h) + k.d * m.sin(2 * h) + k.e * m.cos(2 * h);
}
