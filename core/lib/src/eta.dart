/// ETA with time zones, required speed, what-if scenarios and progress
/// against the plan. Zones are offsets from UTC in minutes (UTC+8 = 480).
library;

/// A wall-clock time in a zone, as a UTC instant.
DateTime toUtc(DateTime local, int zoneMinutes) =>
    DateTime.utc(local.year, local.month, local.day, local.hour, local.minute, local.second).subtract(Duration(minutes: zoneMinutes));

/// A UTC instant as wall-clock time in a zone (returned as a UTC-flagged DateTime
/// whose fields are the local date and time).
DateTime inZone(DateTime utc, int zoneMinutes) => utc.toUtc().add(Duration(minutes: zoneMinutes));

String zoneName(int zoneMinutes) {
  final a = zoneMinutes.abs();
  return 'UTC${zoneMinutes < 0 ? '-' : '+'}${(a ~/ 60).toString().padLeft(2, '0')}:${(a % 60).toString().padLeft(2, '0')}';
}

/// The offsets in use around the world (whole hours, the half hours and the 45s).
final worldZones = <int>[
  for (var h = -12; h <= 14; h++) h * 60,
  -570, -210, 210, 270, 330, 345, 390, 525, 570, 630, 765,
]..sort();

class EtaResult {
  final DateTime etaUtc;
  final DateTime etaLocal; // in the arrival zone
  final double hours;
  const EtaResult(this.etaUtc, this.etaLocal, this.hours);
}

/// Arrival time: departure given as local time in the departure zone.
EtaResult arrival({required double distance, required double speed, required DateTime departureLocal, int departureZone = 0, int arrivalZone = 0, double delayHours = 0}) {
  if (speed <= 0) throw ArgumentError('Speed must be more than zero.');
  final h = distance / speed + delayHours;
  final utc = toUtc(departureLocal, departureZone).add(Duration(seconds: (h * 3600).round()));
  return EtaResult(utc, inZone(utc, arrivalZone), h);
}

/// Speed needed to arrive at a local time in the arrival zone.
/// Null when the arrival is not after the departure (plus any delay).
double? requiredSpeed({required double distance, required DateTime departureLocal, required DateTime arrivalLocal, int departureZone = 0, int arrivalZone = 0, double delayHours = 0}) {
  final h = toUtc(arrivalLocal, arrivalZone).difference(toUtc(departureLocal, departureZone)).inSeconds / 3600 - delayHours;
  return h <= 0 ? null : distance / h;
}

class Scenario {
  final double speed, delayHours;
  final EtaResult eta;
  final double differenceHours; // against the base case: + = later
  const Scenario(this.speed, this.delayHours, this.eta, this.differenceHours);
}

/// What-if table: the base speed and each of [speeds], each with [delayHours].
List<Scenario> scenarios({required double distance, required double baseSpeed, required List<double> speeds, required DateTime departureLocal, int departureZone = 0, int arrivalZone = 0, double delayHours = 0}) {
  final base = arrival(distance: distance, speed: baseSpeed, departureLocal: departureLocal, departureZone: departureZone, arrivalZone: arrivalZone);
  return [
    for (final v in speeds.where((v) => v > 0))
      () {
        final e = arrival(distance: distance, speed: v, departureLocal: departureLocal, departureZone: departureZone, arrivalZone: arrivalZone, delayHours: delayHours);
        return Scenario(v, delayHours, e, e.hours - base.hours);
      }(),
  ];
}

class Progress {
  final double distanceMade, averageSpeed; // since departure
  final double elapsedHours;
  final double aheadHours; // + = ahead of the plan, - = behind
  final EtaResult etaAtPlannedSpeed, etaAtAverageSpeed;
  final double? speedToKeepPlan; // to arrive at the planned ETA from here
  final EtaResult planned;
  const Progress(this.distanceMade, this.averageSpeed, this.elapsedHours, this.aheadHours, this.etaAtPlannedSpeed, this.etaAtAverageSpeed, this.speedToKeepPlan, this.planned);
}

/// Progress against the plan: total distance and planned speed from departure,
/// and where the ship is now (time and distance still to go).
Progress progress({required double totalDistance, required double plannedSpeed, required DateTime departureUtc, required DateTime nowUtc, required double remaining, int arrivalZone = 0}) {
  final elapsed = nowUtc.difference(departureUtc).inSeconds / 3600;
  if (elapsed <= 0) throw ArgumentError('Now must be after the departure.');
  final made = totalDistance - remaining;
  final avg = made / elapsed;
  EtaResult from(double v) {
    final h = remaining / v;
    final utc = nowUtc.add(Duration(seconds: (h * 3600).round()));
    return EtaResult(utc, inZone(utc, arrivalZone), h);
  }

  final plannedUtc = departureUtc.add(Duration(seconds: (totalDistance / plannedSpeed * 3600).round()));
  final planned = EtaResult(plannedUtc, inZone(plannedUtc, arrivalZone), totalDistance / plannedSpeed);
  final plannedRemaining = totalDistance - plannedSpeed * elapsed;
  final left = plannedUtc.difference(nowUtc).inSeconds / 3600;
  return Progress(made, avg, elapsed, (plannedRemaining - remaining) / plannedSpeed, from(plannedSpeed), avg > 0 ? from(avg) : from(plannedSpeed), left > 0 ? remaining / left : null, planned);
}
