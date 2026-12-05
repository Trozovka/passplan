/// Engine-room calculations used by deck and engine officers alike.
library;

import 'dart:math' as m;

/// Engine distance (nm) from propeller pitch (m), revolutions per minute and hours.
double engineDistance({required double pitch, required double rpm, required double hours}) => pitch * rpm * 60 * hours / 1852;

/// Apparent propeller slip (%) = (engine distance - observed distance) / engine distance.
/// Negative slip happens with a following current.
double slipPercent({required double engineDistance, required double observedDistance}) =>
    (engineDistance - observedDistance) / engineDistance * 100;

/// Daily consumption at a new speed (cube law): C2 = C1 x (V2/V1)^3.
double dailyConsumptionAtSpeed({required double c1, required double v1, required double v2}) => c1 * m.pow(v2 / v1, 3);

/// Voyage consumption for a distance at a new speed (square law per distance):
/// Q2 = Q1 x (V2/V1)^2 for the same distance.
double voyageConsumptionAtSpeed({required double q1, required double v1, required double v2}) => q1 * m.pow(v2 / v1, 2);

/// Consumption with a change of displacement: C2 = C1 x (D2/D1)^(2/3).
double consumptionForDisplacement({required double c1, required double d1, required double d2}) => c1 * m.pow(d2 / d1, 2 / 3);

/// Admiralty coefficient = displacement^(2/3) x V^3 / power (kW).
double admiraltyCoefficient({required double displacement, required double speed, required double power}) =>
    m.pow(displacement, 2 / 3) * m.pow(speed, 3) / power;

/// Fuel coefficient = displacement^(2/3) x V^3 / daily consumption (t).
double fuelCoefficient({required double displacement, required double speed, required double daily}) =>
    m.pow(displacement, 2 / 3) * m.pow(speed, 3) / daily;

/// Daily fuel (t) from engine power (kW) and specific fuel oil consumption (g/kWh).
double dailyFuelFromSfoc({required double powerKw, required double sfoc}) => powerKw * sfoc * 24 / 1e6;

/// Days of steaming the fuel on board lasts, less a reserve.
double enduranceDays({required double rob, required double daily, double reserve = 0}) => (rob - reserve) / daily;

/// Fuel needed for a passage, with a margin (%).
double fuelForPassage({required double distance, required double speed, required double daily, double marginPercent = 0}) =>
    distance / speed / 24 * daily * (1 + marginPercent / 100);
