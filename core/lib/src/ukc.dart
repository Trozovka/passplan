/// Under-keel clearance for a leg of the passage plan, step by step as on a
/// company UKC form: dynamic draft (heel, density, squat), allowances, the
/// chart's zone of confidence (CATZOC), required UKC and ECDIS safety settings.
library;

import 'dart:math' as m;

enum Catzoc { a1, a2, b, c, d, u, notAssessed }

/// Depth allowance for the survey quality of the chart (m).
double zocAllowance(Catzoc z, {required double depth, required double draft}) => switch (z) {
      Catzoc.a1 => 0.5 + 0.01 * depth,
      Catzoc.a2 || Catzoc.b => 1.0 + 0.02 * depth,
      Catzoc.c => 2.0 + 0.05 * depth,
      Catzoc.d || Catzoc.u => m.max(0.5 * draft, 2.5 + 0.05 * depth),
      Catzoc.notAssessed => 0,
    };

/// Draft increase from a list or heel: half the beam x tan(heel).
double heelIncrease({required double beam, required double heelDeg}) => beam / 2 * m.tan(heelDeg * m.pi / 180);

/// Sinkage (m) in water lighter than 1.025, from the fresh water allowance (mm).
double densitySinkage({required double fwaMm, required double density}) =>
    density >= 1.025 ? 0 : fwaMm * (1.025 - density) / 0.025 / 1000;

/// Squat (m), Barrass: Cb x S2^(2/3) x V^2.08 / 30, with S2 = As / (Ac - As).
/// In open water the width of influence is B x (7.7 + 20 (1 - Cb)^2); in a
/// channel narrower than that, the channel width is used.
double squatBarrass({required double cb, required double speed, required double beam, required double draft, required double depth, double? channelWidth}) {
  final open = beam * (7.7 + 20 * (1 - cb) * (1 - cb));
  final w = (channelWidth != null && channelWidth > 0 && channelWidth < open) ? channelWidth : open;
  final ship = beam * draft, water = w * depth;
  if (water <= ship) return double.infinity;
  return cb / 30 * m.pow(ship / (water - ship), 2 / 3) * m.pow(speed, 2.08);
}

class UkcInput {
  final double chartedDepth, tide, draft; // m
  final double beam, cb, fwaMm;
  final double speed; // kn
  final double heelDeg, density;
  final double? channelWidth; // m, confined waters only
  final Catzoc catzoc;
  final double tideReduction, bottom, weather, obstruction; // m, allowances
  /// Company policy: required UKC as a fraction of the dynamic draft when the
  /// depth is under 2 x draft, and when it is 2 to 5 x draft.
  final double requiredShallow, requiredMedium;
  const UkcInput({
    required this.chartedDepth, required this.tide, required this.draft, required this.beam, required this.cb,
    required this.speed, this.fwaMm = 0, this.heelDeg = 0, this.density = 1.025, this.channelWidth,
    this.catzoc = Catzoc.notAssessed, this.tideReduction = 0, this.bottom = 0, this.weather = 0, this.obstruction = 0,
    this.requiredShallow = 0.10, this.requiredMedium = 0.20,
  });
}

class UkcResult {
  final double heel, density, squat; // m
  final double dynamicDraft, dynamicUkc;
  final double required, zoc, toMaintain;
  final double safetyDepth, deepContour;
  final bool ok;
  const UkcResult(this.heel, this.density, this.squat, this.dynamicDraft, this.dynamicUkc, this.required, this.zoc, this.toMaintain, this.safetyDepth, this.deepContour, this.ok);
}

UkcResult ukcForLeg(UkcInput i) {
  final water = i.chartedDepth + i.tide;
  final heel = heelIncrease(beam: i.beam, heelDeg: i.heelDeg);
  final dens = densitySinkage(fwaMm: i.fwaMm, density: i.density);
  final sq = squatBarrass(cb: i.cb, speed: i.speed, beam: i.beam, draft: i.draft, depth: water, channelWidth: i.channelWidth);
  final dyn = i.draft + heel + dens + sq;
  final allow = i.tideReduction + i.bottom + i.weather + i.obstruction;
  final ukc = water - i.draft - (allow + heel + dens + sq);
  final req = water < 2 * i.draft ? i.requiredShallow * dyn : (water <= 5 * i.draft ? i.requiredMedium * dyn : 0.0);
  final zoc = zocAllowance(i.catzoc, depth: i.chartedDepth, draft: i.draft);
  final keep = m.max(req, zoc);
  final sd = ((i.draft + keep + allow + heel + dens + sq - i.tide) * 10).ceilToDouble() / 10;
  return UkcResult(heel, dens, sq, dyn, ukc, req, zoc, keep, sd.clamp(0, 30), m.max(5 * i.draft, 30), ukc >= keep);
}
