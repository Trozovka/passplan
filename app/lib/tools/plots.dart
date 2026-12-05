import 'dart:math' as m;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/components/components.dart';
import '../ui/nav_fields.dart';
import '../ui/theme/lb_theme.dart';
import '../ui/tool_screen.dart';
import 'celestial.dart';
import 'common.dart';

const _rad = m.pi / 180;

/// Ring spacing (nm) so the plot fits the intercepts.
double plotRing(List<Lop> lops) {
  final big = lops.fold<double>(1, (a, l) => m.max(a, l.intercept.abs()));
  for (final r in [1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0]) {
    if (big <= r * 3) return r;
  }
  return 200;
}

/// The sight plot: DR at the centre, north up, each line of position drawn
/// across its azimuth at the intercept, and the fix.
class SightPlot extends StatelessWidget {
  final List<Lop> lops;
  final Position? fix;
  final List<String> names;
  const SightPlot({super.key, required this.lops, this.fix, this.names = const []});
  @override
  Widget build(BuildContext context) {
    final c = context.lb.c;
    return CustomPaint(painter: _SightPainter(lops, fix, names, c.border, c.textSecondary, c.accent, c.brass, c.text));
  }
}

class _SightPainter extends CustomPainter {
  final List<Lop> lops;
  final Position? fix;
  final List<String> names;
  final Color grid, muted, line, mark, ink;
  _SightPainter(this.lops, this.fix, this.names, this.grid, this.muted, this.line, this.mark, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final ctr = size.center(Offset.zero);
    final ring = plotRing(lops);
    final scale = m.min(size.width, size.height) / 2 / (ring * 3.3); // px per nm
    final gp = Paint()
      ..color = grid
      ..style = PaintingStyle.stroke;
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(ctr, ring * i * scale, gp);
    }
    canvas.drawLine(Offset(ctr.dx, 0), Offset(ctr.dx, size.height), gp);
    canvas.drawLine(Offset(0, ctr.dy), Offset(size.width, ctr.dy), gp);
    _text(canvas, 'N', Offset(ctr.dx + 4, 2), muted);
    if (lops.isEmpty) return;
    final ap = lops.first.ap;
    Offset at(double east, double north) => ctr + Offset(east * scale, -north * scale);
    for (final (i, l) in lops.indexed) {
      // this line's assumed position relative to the plot centre (advanced lines move)
      final e0 = dLong(ap.lon, l.ap.lon) * 60 * m.cos(ap.lat * _rad), n0 = (l.ap.lat - ap.lat) * 60;
      final ue = m.sin(l.zn * _rad), un = m.cos(l.zn * _rad);
      final pe = e0 + ue * l.intercept, pn = n0 + un * l.intercept;
      final half = ring * 3.2;
      // azimuth line (dashed look: thin) and the line of position across it
      canvas.drawLine(at(e0, n0), at(pe, pn), Paint()
        ..color = muted
        ..strokeWidth = 1);
      canvas.drawLine(at(pe - un * half, pn + ue * half), at(pe + un * half, pn - ue * half), Paint()
        ..color = line
        ..strokeWidth = 2.5);
      _text(canvas, i < names.length ? names[i] : 'LOP ${i + 1}', at(pe + un * half * 0.72, pn - ue * half * 0.72) + const Offset(4, 2), ink);
    }
    canvas.drawCircle(ctr, 4, Paint()..color = muted);
    _text(canvas, 'DR', ctr + const Offset(6, 4), muted);
    if (fix != null) {
      final fe = dLong(ap.lon, fix!.lon) * 60 * m.cos(ap.lat * _rad), fn = (fix!.lat - ap.lat) * 60;
      canvas.drawCircle(at(fe, fn), 9, Paint()
        ..color = mark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5);
      canvas.drawCircle(at(fe, fn), 3, Paint()..color = mark);
      _text(canvas, 'Fix', at(fe, fn) + const Offset(11, -18), ink);
    }
  }

  void _text(Canvas canvas, String s, Offset o, Color c) {
    final tp = TextPainter(text: TextSpan(text: s, style: TextStyle(color: c, fontSize: 14, fontFamily: 'IBM Plex Sans', fontWeight: FontWeight.w600)), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, o);
  }

  @override
  bool shouldRepaint(_SightPainter o) => true;
}

// ------------------------------------------------------------ sky view

class SkyBody {
  final String name;
  final double alt, az, mag;
  final bool planet;
  const SkyBody(this.name, this.alt, this.az, this.mag, this.planet);
}

/// Every almanac body above the horizon at a time and place.
List<SkyBody> skyAt(DateTime utc, Position p) {
  final out = <SkyBody>[];
  for (final n in bodyNames) {
    final a = placeOf(n, utc);
    final r = reduce(ap: p, gha: a.gha, dec: a.dec);
    if (r.hc <= 0) continue;
    final star = starByName(n);
    out.add(SkyBody(n, r.hc, r.zn, star?.mag ?? (n == 'Sun' ? -26 : n == 'Moon' ? -12 : -2), star == null));
  }
  out.sort((a, b) => a.mag.compareTo(b.mag));
  return out;
}

class SkyTool extends ToolScreen {
  const SkyTool({super.key, super.store, super.useKeypad});
  @override
  State<SkyTool> createState() => SkyState();
}

class SkyState extends ToolState<SkyTool> {
  final lat = LatLonInput(true), lon = LatLonInput(false);
  final time = UtcInput();
  @override
  String get title => 'Sky view: what is up';
  @override
  String get toolKey => 'sky';
  @override
  List<Listenable> get extraListenables => [lat.listenable, lon.listenable, time.listenable];
  @override
  Map<String, Object?> saveExtra() => {'lat': lat.toJson(), 'lon': lon.toJson()};
  @override
  void loadExtra(Map<String, dynamic> j) {
    lat.load(j['lat']);
    lon.load(j['lon']);
  }

  @override
  void dispose() {
    lat.dispose();
    lon.dispose();
    time.dispose();
    super.dispose();
  }

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(children: [UtcField('Time', time), gap, LatLonField('Latitude', lat), gap, LatLonField('Longitude', lon)]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    final la = lat.value, lo = lon.value, t = time.value;
    if (la == null || lo == null || t == null) return needs('Enter the time and position.');
    final sky = skyAt(t, Position(la, lo));
    final c = context.lb.c;
    return [
      SectionCard(children: [
        AspectRatio(aspectRatio: 1, child: CustomPaint(painter: _SkyPainter(sky, c.border, c.textSecondary, c.accent, c.brass, c.text))),
        const SizedBox(height: 6),
        Text('Zenith at the centre, horizon at the edge, north up, east to the right (as you look at a chart, not up at the sky). Rings at 30° and 60° altitude.', style: Theme.of(context).textTheme.bodySmall),
      ]),
      gap,
      SectionCard(children: [
        BreakdownTable(initiallyOpen: true, title: 'Above the horizon (${sky.length})', rows: [
          for (final b in sky) BreakdownRow(b.name, '${fmtDegMin(b.alt, minDecimals: 0)}  ${fmtBearing(b.az)}', ''),
        ]),
      ]),
      gap,
      const StatusChip(LbStatus.note('For star sights pick three or more bodies spread around the horizon, between 15° and 70° altitude.')),
    ];
  }
}

class _SkyPainter extends CustomPainter {
  final List<SkyBody> sky;
  final Color grid, muted, star, planet, ink;
  _SkyPainter(this.sky, this.grid, this.muted, this.star, this.planet, this.ink);
  @override
  void paint(Canvas canvas, Size size) {
    final ctr = size.center(Offset.zero), r = m.min(size.width, size.height) / 2 - 18;
    final gp = Paint()
      ..color = grid
      ..style = PaintingStyle.stroke;
    for (final a in [0, 30, 60]) {
      canvas.drawCircle(ctr, r * (90 - a) / 90, gp);
    }
    for (final (t, d) in [('N', 0), ('E', 90), ('S', 180), ('W', 270)]) {
      final o = ctr + Offset(m.sin(d * _rad), -m.cos(d * _rad)) * (r + 9);
      _text(canvas, t, o - const Offset(5, 9), muted, 14);
    }
    for (final b in sky) {
      final rr = r * (90 - b.alt) / 90;
      final o = ctr + Offset(m.sin(b.az * _rad) * rr, -m.cos(b.az * _rad) * rr);
      final big = b.name == 'Sun' || b.name == 'Moon';
      final dot = big ? 9.0 : (4.5 - b.mag).clamp(2.0, 6.5);
      canvas.drawCircle(o, dot, Paint()..color = b.planet ? planet : star);
      if (big || b.planet || b.mag < 1.3) _text(canvas, b.name, o + Offset(dot + 3, -8), ink, 13);
    }
  }

  void _text(Canvas canvas, String s, Offset o, Color c, double size) {
    final tp = TextPainter(text: TextSpan(text: s, style: TextStyle(color: c, fontSize: size, fontFamily: 'IBM Plex Sans')), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, o);
  }

  @override
  bool shouldRepaint(_SkyPainter o) => true;
}
