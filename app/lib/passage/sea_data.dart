import 'package:core/core.dart';
import 'package:flutter/services.dart' show rootBundle;

/// The sea lanes, coast points and port list (assets/sea), read once.
/// Sources and terms: assets/sea/DATA-SOURCES.md.
class SeaData {
  final SeaNetwork network;
  final SeaCoast coast;
  final SeaPorts ports;
  const SeaData(this.network, this.coast, this.ports);

  static SeaData? _loaded;
  static Future<SeaData> load() async {
    if (_loaded != null) return _loaded!;
    final net = await rootBundle.load('assets/sea/marnet20.srn');
    final coast = await rootBundle.load('assets/sea/coast.scp');
    final ports = await rootBundle.loadString('assets/sea/ports.tsv');
    return _loaded = SeaData(SeaNetwork.fromBytes(net.buffer.asUint8List(net.offsetInBytes, net.lengthInBytes)), SeaCoast.fromBytes(coast.buffer.asUint8List(coast.offsetInBytes, coast.lengthInBytes)), SeaPorts.fromTsv(ports));
  }

  /// For tests: use data read some other way, or forget what was read.
  static void use(SeaData? d) => _loaded = d;
}

/// Passes offered as plain switches, with the words a seafarer uses.
const seaPassNames = <String, String>{
  'suez': 'Suez Canal',
  'panama': 'Panama Canal',
  'malacca': 'Malacca Strait',
  'babelmandeb': 'Bab el Mandeb',
  'gibraltar': 'Strait of Gibraltar',
  'dover': 'Dover Strait',
  'kiel': 'Kiel Canal',
  'magellan': 'Strait of Magellan',
  'bering': 'Bering Strait',
  'corinth': 'Corinth Canal',
};

const seaDraftNote = 'A draft route from the sea lanes. It does not know depths, small islands, reefs, traffic separation schemes, ice or weather. Check and move every waypoint on the chart.';

/// A draft passage plan route from a sea route: thinned waypoints, great
/// circle for legs of 300 nm or more, rhumb line for shorter ones.
RoutePlan routePlanFromSea(SeaRoute r, {required String from, required String to, double toleranceNm = 2}) {
  final pts = r.waypoints(toleranceNm);
  return RoutePlan(name: '$from to $to', waypoints: [
    for (final (i, p) in pts.indexed)
      Waypoint(
        name: i == 0 ? from : (i == pts.length - 1 ? to : 'WP ${i.toString().padLeft(2, '0')}'),
        lat: p.lat,
        lon: p.lon,
        leg: i > 0 && seaDistanceNm(pts[i - 1], p) >= 300 ? LegType.greatCircle : LegType.rhumb,
        remarks: i == 0 ? 'Draft route from sea lanes: check every waypoint on the chart' : '',
      ),
  ]);
}
