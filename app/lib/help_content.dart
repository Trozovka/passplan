/// PassPlan help: text only, offline. Formulas are lines starting with "= ".
class HelpSection {
  final String title;
  final List<String> body;
  const HelpSection(this.title, this.body);
}

class HelpGroup {
  final String title;
  final List<HelpSection> sections;
  const HelpGroup(this.title, this.sections);
}

const helpGroups = [
  HelpGroup('Getting started', [
    HelpSection('How PassPlan works', [
      'Pick a tool on the Tools tab. Enter the figures; the answer appears as you type, with the working underneath.',
      'Every entry is saved as you type. Positions are degrees and minutes with N/S or E/W; times are always UTC.',
      'Everything works offline at sea, including the almanac: PassPlan computes the Sun, planets and 57 stars itself.',
    ]),
  ]),
  HelpGroup('Passage plan', [
    HelpSection('Building a plan', [
      'Tools, Passage plan, New plan. Add waypoints by latitude and longitude, from your saved waypoints, or by tapping the Map tab with "Add by tapping" on.',
      'The usual way: plot the route on the ECDIS, export it to a USB stick, then Import here. PassPlan reads RTZ (the standard every modern ECDIS exports), Transas RT3, GPX, and CSV or text waypoint lists from Furuno, JRC and others, whatever the column order. It computes each leg on WGS-84, as the ECDIS does, so courses, distances and the total agree.',
      'A leg can be a rhumb line or a great circle. A great-circle leg can be split into rhumb legs every so many miles, which is how it is steered.',
    ]),
    HelpSection('UKC sheet', [
      'Enter the ship once (maximum draft, beam, Cb, FWA), then a line for each berth, anchorage or stretch: least depth, tide, speed, channel width if confined, heel, density and the chart\'s CATZOC.',
      '= dynamic draft = draft + heel increase + density sinkage + squat',
      '= dynamic UKC = depth + tide - draft - allowances - heel - density - squat',
      '= squat (Barrass) = Cb x S2^(2/3) x V^2.08 / 30,  S2 = ship section / (water section - ship section)',
      'The line also gives the ECDIS safety depth and contour, and the deep contour.',
    ]),
    HelpSection('Charts, export and the phone', [
      'Charts tab: import the list your chart agent exports for the route, or add charts and publications by hand with the correction week.',
      'Summary and export: Excel (Summary, Waypoints, UKC, Charts; choose the waypoint columns your company form needs), RTZ for the ECDIS, and CSV.',
      'OpenCPN: Send to OpenCPN writes the route as GPX and opens it in OpenCPN on this computer (Route and Mark Manager). On another computer or the phone, use GPX and import it there.',
      'To carry plans to the phone or another computer: Passage plans, Export all, then Import on the other device.',
      'The map is a coarse outline for overview only. Route checking against the chart is done on the ECDIS.',
    ]),
  ]),
  HelpGroup('Method and formulas', [
    HelpSection('Great circle (Bowditch 1208)', [
      '= cos D = sin L1 sin L2 + cos L1 cos L2 cos DLo',
      '= tan C = sin DLo / (cos L1 tan L2 - sin L1 cos DLo)',
      'Vertex: the highest latitude of the track. Composite sailing follows great circles to and from a limiting latitude, and the parallel between.',
    ]),
    HelpSection('Mercator sailing', [
      '= tan C = DLo / DMP     D = DLat / cos C',
      'Meridional parts on the WGS-84 spheroid. On an east-west course, parallel sailing: departure = DLo x cos L.',
    ]),
    HelpSection('Current', [
      'Course to steer: the current\'s component across the track is cancelled by heading into it; the speed made good is the ship\'s remaining speed along the track plus the current\'s.',
    ]),
    HelpSection('Radar CPA', [
      'Relative motion from two plots; the target\'s true motion is relative motion plus own ship\'s. CPA is the closest distance on the relative motion line; TCPA when it is reached.',
    ]),
    HelpSection('Squat and UKC (Barrass)', [
      '= Squat = Cb x V² / 100 (open water)    Cb x V² / 50 (confined channel)',
      '= UKC = charted depth + height of tide - draft - squat',
    ]),
    HelpSection('Port to port distance', [
      'A planning distance and a draft route between two ports, along a network of shipping lanes. A tick means the ship may use that canal or strait. Take the tick off Suez to compare with the route round the Cape. With a speed, a departure time and the daily consumption it gives the steaming time, the ETA and the fuel for the passage.',
      'Open-sea legs are made straight (great circle) where the leg keeps 10 miles from every coastline of a small-scale world map. Near land, in straits and in canals the lanes are kept.',
      'It does not know depths, small islands, reefs, traffic separation schemes, ice, weather or war risk areas. Expect it to read about one per cent long. Check and move every waypoint on the chart.',
      'Checked: Santos to Lagos 3,623 nm against 3,594 nm on a real ECDIS passage plan; Singapore to Rotterdam 8,392 nm via Suez and 11,861 nm via the Cape against about 8,300 and 11,750 in published tables.',
      'Data: sea lanes from Eurostat SeaRoute (EUPL-1.2 licence); coastline from Natural Earth (public domain); ports from the NGA World Port Index, Pub. 150 (public domain). The route engine is open source: github.com/Trozovka/seafarer-route.',
    ]),
    HelpSection('Wheel-over, turning and stopping', [
      'A constant-radius turn, as used for wheel-over lines. F is the run after the helm order before she starts to turn (from the manoeuvring booklet), R the turn radius, A the alteration.',
      '= wheel-over before the waypoint = F + R tan(A / 2)',
      '= wheel-over line off the new track = F sin A + R (1 - cos A)',
      '= advance = F + R sin A;  transfer = R (1 - cos A)',
      '= R (nm) = speed (kn) / (rate of turn (°/min) x 1.047)',
      'Stopping: an estimate scaled from your own crash-stop trial.',
      '= S = S trial x (displacement / trial displacement) x (speed / trial speed)²',
    ]),
    HelpSection('Cross-track distance', [
      'Distance of the ship from the great-circle line between two waypoints, with the distance made good along the leg and the distance to go.',
    ]),
    HelpSection('True, magnetic, compass', [
      '= True = Magnetic + variation;  Magnetic = Compass + deviation  (East +, West -)',
    ]),
    HelpSection('Tidal window for a draft', [
      'In Tides: height and time. The height of tide needed is worked from your draft, then the tool gives the times between which the tide is at or above it.',
      '= height needed = draft + squat and allowances + UKC required - least charted depth',
    ]),
    HelpSection('Tide by harmonic constants', [
      'Admiralty simplified harmonic method (NP 159). You enter the port\'s constants from the tide tables (mean level, g and H of M2, S2, K1, O1, the shallow water corrections) and the day\'s tidal angles A and factors F.',
      '= height = ML + seasonal + R cos r + h4 + h6 + diurnal part',
      '= R cos r = sum of H x F x cos(angle + g) for M2 and S2;  h4 = R² F4 cos(2r + f4);  h6 = R³ F6 cos(3r + f6)',
      'PassPlan draws the day\'s curve and lists the high and low waters. Free, and no tide data is stored in the app.',
    ]),
    HelpSection('Almanac', [
      'The Moon from the ELP 2000-82B lunar theory (Meeus ch. 47), with moonrise, moonset and phases.',
      'How far ahead: the Sun, planet and star positions hold for centuries, but GHA also needs the Earth-rotation correction (Delta T), which is only known well for some decades ahead. PassPlan therefore warns on dates more than 30 years away and does not claim an almanac "to the year 2999".',
      'Sun and planets from the VSOP87 planetary theory, stars from the Hipparcos catalogue with proper motion, precession, nutation and aberration (Meeus, Astronomical Algorithms). Checked against Meeus\' worked examples and the Nautical Almanac to 0.1\'.',
    ]),
    HelpSection('Sight reduction', [
      '= Ho = Hs - index error - dip - refraction ± semi-diameter + parallax',
      '= dip (\') = 1.76 x √(height of eye in m)',
      '= sin Hc = sin L sin d + cos L cos d cos LHA',
      'Intercept = Ho - Hc, towards the body when positive. Two or more lines give the fix (least squares); with course and speed, earlier lines are run on to the time of the last sight.',
    ]),
    HelpSection('Compass error', [
      'By azimuth: true azimuth computed for the time and position, minus the bearing taken. By amplitude: sin A = sin dec / cos lat, with the Sun\'s centre on the celestial horizon.',
      '= Deviation = compass error - variation (East +, West -)',
    ]),
  ]),
  HelpGroup('References', [
    HelpSection('Sources', [
      'Bowditch, N. The American Practical Navigator (NGA Pub. 9).',
      'Meeus, J. Astronomical Algorithms, 2nd ed.',
      'HM Nautical Almanac Office / USNO. The Nautical Almanac.',
      'Bretagnon, P. and Francou, G. VSOP87 planetary theory (IMCCE).',
      'Barrass, C.B. Ship Squat and Interaction.',
      'IMO. COLREGs 1972.',
    ]),
  ]),
];
