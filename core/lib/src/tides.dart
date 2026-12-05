/// Tidal height and time between high and low water, by the cosine curve
/// (the shape the Admiralty tidal curve is based on), and the rule of twelfths.
library;

import 'dart:math' as m;

class TideEvent {
  final DateTime time;
  final double height; // m above chart datum
  const TideEvent(this.time, this.height);
}

/// Height at [t] between two consecutive tides [a] and [b] (one high, one low).
double heightAt(TideEvent a, TideEvent b, DateTime t) {
  final total = b.time.difference(a.time).inSeconds;
  final f = (t.difference(a.time).inSeconds / total).clamp(0.0, 1.0);
  return a.height + (b.height - a.height) * (1 - m.cos(m.pi * f)) / 2;
}

/// First time between [a] and [b] when the tide is at [height]; null if never.
DateTime? timeForHeight(TideEvent a, TideEvent b, double height) {
  final lo = m.min(a.height, b.height), hi = m.max(a.height, b.height);
  if (height < lo - 1e-9 || height > hi + 1e-9) return null;
  final x = ((height - a.height) / (b.height - a.height)).clamp(0.0, 1.0);
  final f = m.acos(1 - 2 * x) / m.pi;
  return a.time.add(Duration(seconds: (b.time.difference(a.time).inSeconds * f).round()));
}

/// Rule of twelfths: fraction of the range risen/fallen after whole hours
/// of a 6-hour tide: 1, 2, 3, 3, 2, 1 twelfths.
double twelfthsAfterHours(int hours) => const [0, 1, 3, 6, 9, 11, 12][hours.clamp(0, 6)] / 12;

/// Secondary port: apply time and height differences from the tide tables.
TideEvent secondary(TideEvent standard, {required Duration timeDifference, required double heightDifference}) =>
    TideEvent(standard.time.add(timeDifference), standard.height + heightDifference);

/// Tidal window: from [a] to [b], when is there at least [required] m of tide?
/// Returns the start and end (either may be null when always / never).
({DateTime? from, DateTime? until}) tidalWindow(TideEvent a, TideEvent b, double required) {
  final t = timeForHeight(a, b, required);
  final rising = b.height > a.height;
  if (t == null) {
    final enough = m.min(a.height, b.height) >= required;
    return enough ? (from: a.time, until: b.time) : (from: null, until: null);
  }
  return rising ? (from: t, until: b.time) : (from: a.time, until: t);
}

// ------------------------------------------------------------ simplified harmonic method

/// A port's harmonic constants, from the tide tables (Part III): mean level,
/// the four main constituents (g in degrees, H in metres), the shallow-water
/// corrections and the seasonal change in mean level.
class HarmonicPort {
  final double meanLevel, seasonal;
  final double gM2, hM2, gS2, hS2, gK1, hK1, gO1, hO1;
  final double f4, bigF4, f6, bigF6; // quarter- and sixth-diurnal: angle (deg) and factor
  const HarmonicPort({
    required this.meanLevel, this.seasonal = 0,
    required this.gM2, required this.hM2, required this.gS2, required this.hS2,
    required this.gK1, required this.hK1, required this.gO1, required this.hO1,
    this.f4 = 0, this.bigF4 = 0, this.f6 = 0, this.bigF6 = 0,
  });
}

/// The day's tidal angles A (degrees) and factors F for the four constituents,
/// from the tide tables' daily table.
class TidalDay {
  final double aM2, fM2, aS2, fS2, aK1, fK1, aO1, fO1;
  const TidalDay({required this.aM2, required this.fM2, required this.aS2, required this.fS2, required this.aK1, required this.fK1, required this.aO1, required this.fO1});
}

/// Height of tide (m above chart datum) at [hours] after 0000 of the day, by
/// the Admiralty simplified harmonic method (NP 159). With [next] (the
/// following day's angles and factors) the angles and factors run through the
/// day as in the tables; without it the standard hourly speeds are used.
double harmonicHeight(HarmonicPort p, TidalDay d, double hours, {TidalDay? next}) {
  const rad = m.pi / 180;
  double fall(double a1, double? a2, double std, bool semi) {
    if (a2 == null) return std * 24;
    final x = ((a1 - a2) % 360 + 360) % 360;
    // one day's change of angle: about 697 and 720 for M2 and S2, 361 and 335 for K1 and O1
    return semi ? (x + 360 < 600 ? x + 720 : x + 360) : (x > 300 ? x : x + 360);
  }

  double ang(double a1, double? a2, double std, bool semi) => a1 - hours * fall(a1, a2, std, semi) / 24;
  double fac(double f1, double? f2) => f2 == null ? f1 : f1 + hours * (f2 - f1) / 24;

  final m2 = (ang(d.aM2, next?.aM2, 28.984, true) + p.gM2) * rad, s2 = (ang(d.aS2, next?.aS2, 30, true) + p.gS2) * rad;
  final k1 = (ang(d.aK1, next?.aK1, 15.041, false) + p.gK1) * rad, o1 = (ang(d.aO1, next?.aO1, 13.943, false) + p.gO1) * rad;
  final hm = p.hM2 * fac(d.fM2, next?.fM2), hs = p.hS2 * fac(d.fS2, next?.fS2);
  final c = hm * m.cos(m2) + hs * m.cos(s2), s = hm * m.sin(m2) + hs * m.sin(s2);
  final bigR = m.sqrt(c * c + s * s), r = m.atan2(s, c);
  final h4 = bigR * bigR * p.bigF4 * m.cos(2 * r + p.f4 * rad);
  final h6 = bigR * bigR * bigR * p.bigF6 * m.cos(3 * r + p.f6 * rad);
  final diurnal = p.hK1 * fac(d.fK1, next?.fK1) * m.cos(k1) + p.hO1 * fac(d.fO1, next?.fO1) * m.cos(o1);
  return p.meanLevel + p.seasonal + c + h4 + h6 + diurnal;
}

class TideTurn {
  final double hours, height;
  final bool high;
  const TideTurn(this.hours, this.height, this.high);
}

/// High and low waters of the day (times in hours after 0000), found by
/// following the curve every 3 minutes and refining each turn.
List<TideTurn> harmonicTurns(HarmonicPort p, TidalDay d, {TidalDay? next}) {
  double h(double t) => harmonicHeight(p, d, t, next: next);
  final out = <TideTurn>[];
  const step = 0.05;
  for (var t = step; t < 24 - step / 2; t += step) {
    final a = h(t - step), b = h(t), c = h(t + step);
    if ((b > a && b >= c) || (b < a && b <= c)) {
      // vertex of the parabola through the three points
      final den = a - 2 * b + c;
      final dt = den == 0 ? 0.0 : 0.5 * (a - c) / den * step;
      out.add(TideTurn(t + dt, h(t + dt), b > a));
    }
  }
  return out;
}
