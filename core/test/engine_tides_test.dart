import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  harmonicTests();
  test('engine distance and slip', () {
    final ed = engineDistance(pitch: 4.5, rpm: 100, hours: 24);
    expect(ed, closeTo(349.9, 0.1));
    expect(slipPercent(engineDistance: ed, observedDistance: 315), closeTo(9.97, 0.01));
  });
  test('cube and square laws', () {
    expect(dailyConsumptionAtSpeed(c1: 30, v1: 14, v2: 12), closeTo(30 * 216 / 343, 1e-9));
    expect(voyageConsumptionAtSpeed(q1: 300, v1: 14, v2: 12), closeTo(300 * 144 / 196, 1e-9));
  });
  test('fuel from SFOC, endurance, passage fuel', () {
    expect(dailyFuelFromSfoc(powerKw: 8000, sfoc: 175), closeTo(33.6, 1e-9));
    expect(enduranceDays(rob: 600, daily: 30, reserve: 60), 18);
    expect(fuelForPassage(distance: 3600, speed: 12.5, daily: 30, marginPercent: 10), closeTo(396, 1e-9));
  });
  group('tides (cosine curve)', () {
    final lw = TideEvent(DateTime(2026, 12, 1, 6), 0.4), hw = TideEvent(DateTime(2026, 12, 1, 12, 12), 3.8);
    test('half time = half range; ends are exact', () {
      expect(heightAt(lw, hw, DateTime(2026, 12, 1, 9, 6)), closeTo(2.1, 1e-9));
      expect(heightAt(lw, hw, lw.time), closeTo(0.4, 1e-12));
    });
    test('time for height is the inverse', () {
      final t = timeForHeight(lw, hw, 3.0)!;
      expect(heightAt(lw, hw, t), closeTo(3.0, 0.001));
      expect(timeForHeight(lw, hw, 4.5), isNull);
    });
    test('window on a rising tide starts when the height is reached', () {
      final w = tidalWindow(lw, hw, 2.1);
      expect(w.from, DateTime(2026, 12, 1, 9, 6));
      expect(w.until, hw.time);
    });
    test('rule of twelfths', () {
      expect(twelfthsAfterHours(3), 0.5);
      expect(twelfthsAfterHours(1), 1 / 12);
    });
  });
}

// Admiralty simplified harmonic method, against John's "3-HARMONIC TIDE.xls"
// (Tanjung Pagar example, 11 Aug 2009).
void harmonicTests() {
  const port = HarmonicPort(
    meanLevel: 1.67, seasonal: -0.1, gM2: 323, hM2: 0.81, gS2: 18, hS2: 0.32, gK1: 115, hK1: 0.3, gO1: 60, hO1: 0.3,
    f4: 12, bigF4: 0.022, f6: 227, bigF6: 0.014,
  );
  const day = TidalDay(aM2: 109, fM2: 0.90, aS2: 13, fS2: 1.11, aK1: 144, fK1: 1.06, aO1: 349, fO1: 1.04);
  const next = TidalDay(aM2: 132, fM2: 0.92, aS2: 13, fS2: 1.12, aK1: 143, fK1: 1.06, aO1: 14, fO1: 1.08);

  test('harmonic height at 0000 = 2.2399 m and at 0006 = 2.2848 m (workbook Q23, Q24)', () {
    expect(harmonicHeight(port, day, 0, next: next), closeTo(2.239917348, 1e-6));
    expect(harmonicHeight(port, day, 0.1, next: next), closeTo(2.284761244, 2e-4));
  });
  test('high water 2.69 m near 0148 and low water 0.50 m near 0806 (workbook HW / LW)', () {
    final turns = harmonicTurns(port, day, next: next);
    final hw = turns.where((t) => t.high).reduce((a, b) => a.height > b.height ? a : b);
    final lw = turns.where((t) => !t.high).reduce((a, b) => a.height < b.height ? a : b);
    expect(hw.height, closeTo(2.68758, 0.01));
    expect(hw.hours, closeTo(0.075 * 24, 0.1));
    expect(lw.height, closeTo(0.496611, 0.01));
    expect(lw.hours, closeTo(0.3375 * 24, 0.1));
    expect(turns.length, inInclusiveRange(3, 5));
  });
  test('without the next day the standard speeds give nearly the same curve', () {
    expect(harmonicHeight(port, day, 6), closeTo(harmonicHeight(port, day, 6, next: next), 0.03));
  });
}
