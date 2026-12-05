import 'package:material_ui/material_ui.dart';

import '../services/licence.dart';
import '../store.dart';
import '../tools/celestial.dart';
import '../tools/compass.dart';
import '../tools/engine.dart';
import '../passage/plan.dart';
import '../passage/plan_screens.dart';
import '../tools/handling.dart';
import '../tools/more.dart';
import '../tools/passage.dart';
import '../tools/plots.dart';
import '../tools/units.dart';
import '../tools/p2p.dart';
import '../tools/quick.dart';
import '../tools/watch.dart';
import '../ui/components/components.dart';
import '../ui/layout.dart';
import '../ui/theme/tokens.dart';
import '../ui/theme_menu.dart';
import 'premium_sheet.dart';

class ToolDef {
  final String key, title, line;
  final IconData icon;
  final bool pro;
  final Widget Function(AppStore store) page;
  const ToolDef(this.key, this.title, this.line, this.icon, this.page, {this.pro = false});
}

/// Tools grouped by the officer's duty. Celestial is last and can be hidden
/// in Settings (for ships that carry no sextant).
final toolGroups = <(String, List<ToolDef>)>[
  ('Passage', [
    ToolDef('plans', 'Passage plan', 'Waypoints, map, UKC, charts, Excel and RTZ', Icons.route_outlined, (s) => PlansScreen(store: s, plans: planStore), pro: true),
    ToolDef('p2p', 'Port to port distance', 'Sea route between two ports; avoid Suez, Panama', Icons.alt_route, (s) => P2pTool(store: s)),
    ToolDef('gc', 'Great circle and rhumb line', 'Distance, courses, vertex, waypoints', Icons.public, (s) => GreatCircleTool(store: s)),
    ToolDef('eta', 'ETA and speed', 'Arrival time, speed needed', Icons.schedule, (s) => EtaTool(store: s)),
    ToolDef('sdt', 'Speed, distance, time', 'Any two give the third', Icons.speed, (s) => SdtTool(store: s)),
    ToolDef('noonreport', 'Noon report', 'Day\'s run, slip, voyage summary', Icons.summarize_outlined, (s) => NoonReportTool(store: s)),
  ]),
  ('Position', [
    ToolDef('dr', 'Dead reckoning', 'Position from course and distance', Icons.near_me_outlined, (s) => DeadReckoningTool(store: s)),
    ToolDef('xtd', 'Cross-track distance', 'How far off the leg, and to go', Icons.linear_scale, (s) => XtdTool(store: s)),
    ToolDef('current', 'Current and course to steer', 'Set and drift, allowance', Icons.waves, (s) => CurrentTool(store: s)),
    ToolDef('horizon', 'Horizon and light range', 'Dipping distance, distance off', Icons.visibility_outlined, (s) => HorizonTool(store: s)),
  ]),
  ('Watchkeeping', [
    ToolDef('cpa', 'Radar plot: CPA and TCPA', 'Two plots, target course and speed', Icons.radar, (s) => CpaTool(store: s)),
    ToolDef('wind', 'True wind', 'From the apparent wind', Icons.air, (s) => WindTool(store: s)),
    ToolDef('sums', 'Dew point, interpolation', 'Ventilation, zone time', Icons.thermostat_outlined, (s) => WeatherSumsTool(store: s)),
  ]),
  ('Tides and UKC', [
    ToolDef('squat', 'Squat and UKC', 'Barrass; highest safe speed', Icons.vertical_align_bottom, (s) => SquatTool(store: s)),
    ToolDef('tide', 'Tides: height and time', 'Between high and low water', Icons.water, (s) => TideTool(store: s)),
    ToolDef('stream', 'Tidal stream rate', 'Between springs and neaps', Icons.swap_calls, (s) => TidalStreamTool(store: s)),
    ToolDef('harmonic', 'Tide by harmonic constants', 'Curve, high and low water for any port', Icons.ssid_chart, (s) => HarmonicTideTool(store: s)),
  ]),
  ('Ship handling', [
    ToolDef('turn', 'Wheel-over, turning and stopping', 'Wheel-over point, advance, transfer', Icons.turn_right, (s) => TurnTool(store: s)),
    ToolDef('anchor', 'Anchoring', 'Chain to veer, swinging circle', Icons.anchor, (s) => AnchorTool(store: s)),
  ]),
  ('Compass', [
    ToolDef('compass', 'Compass error', 'Azimuth or amplitude; deviation', Icons.explore_outlined, (s) => CompassErrorTool(store: s)),
    ToolDef('tmc', 'True, magnetic, compass', 'Course and bearing conversion', Icons.compare_arrows, (s) => CourseTool(store: s)),
    ToolDef('deviation', 'Deviation card', 'Coefficients and curve from a swing', Icons.show_chart, (s) => DeviationTool(store: s)),
  ]),
  ('Fuel and performance', [
    ToolDef('fuel', 'Fuel', 'Cube law, passage fuel, endurance', Icons.local_gas_station_outlined, (s) => FuelTool(store: s)),
    ToolDef('slip', 'Propeller slip', 'Engine distance and slip', Icons.settings_outlined, (s) => SlipTool(store: s)),
    ToolDef('units', 'Unit converter', 'Tons, volume, stowage factor', Icons.swap_horiz, (s) => UnitConverterScreen(store: s)),
  ]),
  ('Celestial', [
    ToolDef('suntimes', 'Sun and Moon times', 'Rise, set, twilight, Moon phases', Icons.wb_twilight, (s) => SunTimesTool(store: s)),
    ToolDef('sight', 'Sight reduction and fix', 'Sun, planets, stars; running fix', Icons.my_location, (s) => SightTool(store: s), pro: true),
    ToolDef('noon', 'Noon latitude', 'Time of noon and latitude', Icons.wb_sunny_outlined, (s) => NoonTool(store: s)),
    ToolDef('polaris', 'Latitude by Polaris', 'Exact, no tables', Icons.star_outline, (s) => PolarisTool(store: s), pro: true),
    ToolDef('sky', 'Sky view', 'Which stars and planets are up', Icons.nights_stay_outlined, (s) => SkyTool(store: s), pro: true),
    ToolDef('almanac', 'Almanac', 'GHA and declination at any second', Icons.menu_book_outlined, (s) => AlmanacTool(store: s), pro: true),
    ToolDef('starid', 'Star identification', 'Which star did I shoot?', Icons.auto_awesome_outlined, (s) => StarIdTool(store: s), pro: true),
  ]),
];

/// The tools of the Celestial group that stay when the group is hidden.
const celestialAlwaysShown = {'suntimes'};

class HomeScreen extends StatelessWidget {
  final AppStore store;
  const HomeScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([store, licence]),
        builder: (context, _) => Scaffold(
          appBar: AppBar(
            title: Text(context.form == LbForm.phone ? appName : 'Tools'),
            actions: [ThemeMenuButton(store: store), const SizedBox(width: Lb.s1)],
          ),
          body: LayoutBuilder(builder: (context, box) {
            final cols = box.maxWidth >= 1500 ? 4 : box.maxWidth >= 900 ? 3 : box.maxWidth >= 600 ? 3 : 2;
            final tt = Theme.of(context).textTheme;
            return ListView(padding: EdgeInsets.all(box.maxWidth < 600 ? Lb.s2 : Lb.s3), children: [
              for (final (name, all) in toolGroups)
                for (final tools in [
                  name == 'Celestial' && store.prefs['hideCelestial'] == true ? all.where((t) => celestialAlwaysShown.contains(t.key)).toList() : all,
                ]) ...[
                  Padding(padding: const EdgeInsets.fromLTRB(4, Lb.s1, 4, Lb.s1), child: Text(name == 'Celestial' && tools.length != all.length ? 'Sun and Moon' : name, style: tt.titleLarge)),
                TileGrid(columns: cols, children: [
                  for (final t in tools)
                    ToolTile(
                      icon: t.icon,
                      title: t.title,
                      status: t.line,
                      pro: t.pro && !licence.premium,
                      onTap: () {
                        if (t.pro && !licence.premium) {
                          showPremium(context, feature: t.title);
                          return;
                        }
                        Navigator.push(context, MaterialPageRoute(builder: (_) => t.page(store)));
                      },
                    ),
                ]),
                const SizedBox(height: Lb.s2),
              ],
            ]);
          }),
        ),
      );
}
