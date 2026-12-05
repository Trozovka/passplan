import 'dart:math' as m;
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/nav_fields.dart';
import '../ui/theme/lb_theme.dart';

/// World coastline (Natural Earth, public domain), loaded once.
class Coast {
  static List<Float32List>? _lines;
  static Future<List<Float32List>> load() async {
    if (_lines != null) return _lines!;
    final data = await rootBundle.load('assets/coast.bin');
    final out = <Float32List>[];
    var o = 0;
    while (o + 2 <= data.lengthInBytes) {
      final n = data.getUint16(o, Endian.little);
      o += 2;
      final l = Float32List(n * 2);
      for (var i = 0; i < n; i++) {
        l[i * 2] = data.getInt16(o, Endian.little) / 100;
        l[i * 2 + 1] = data.getInt16(o + 2, Endian.little) / 100;
        o += 4;
      }
      out.add(l);
    }
    return _lines = out;
  }

  static Path? _land;

  /// The land as one shape in degrees (x = longitude, y = Mercator y, north
  /// up), to be filled. Pieces cut at a meridian are joined end to end first.
  static Path land(List<Float32List> lines) {
    if (_land != null && lines.isNotEmpty) return _land!;
    final open = <List<double>>[], path = Path();
    void add(List<double> l) {
      path.moveTo(l[0], _mercY(l[1]));
      for (var i = 2; i < l.length; i += 2) {
        path.lineTo(l[i], _mercY(l[i + 1]));
      }
      path.close();
    }

    for (final l in lines) {
      if (l.length < 6) continue;
      final closed = l[0] == l[l.length - 2] && l[1] == l[l.length - 1];
      closed ? add(l) : open.add(l.toList());
    }
    // join pieces where one ends on the point the next one starts
    var joined = true;
    while (joined) {
      joined = false;
      outer:
      for (var i = 0; i < open.length; i++) {
        for (var j = 0; j < open.length; j++) {
          if (i == j) continue;
          final a = open[i], b = open[j];
          if (a[a.length - 2] == b[0] && a[a.length - 1] == b[1]) {
            a.addAll(b.skip(2));
            open.removeAt(j);
            joined = true;
            break outer;
          }
        }
      }
    }
    open.forEach(add);
    if (lines.isNotEmpty) _land = path;
    return path;
  }
}

double _mercY(double lat) =>
    m.log(m.tan(m.pi / 4 + lat.clamp(-85.0, 85.0) * m.pi / 360)) * 180 / m.pi;
double _latOf(double y) =>
    (2 * m.atan(m.exp(y * m.pi / 180)) - m.pi / 2) * 180 / m.pi;

/// Overview chart of a route on a Mercator world outline. Drag to pan, pinch
/// or scroll to zoom. With [onTap], a tap gives the position (to add a waypoint).
/// For overview only: the outline is coarse and must never be used to navigate.
class RouteMap extends StatefulWidget {
  final List<Waypoint> waypoints;
  final void Function(double lat, double lon)? onTap;
  final int? selected;

  /// true when the map sits inside a page that scrolls: a finger on the map
  /// then moves the map, not the page.
  final bool inScroll;
  const RouteMap({
    super.key,
    required this.waypoints,
    this.onTap,
    this.selected,
    this.inScroll = false,
  });
  @override
  State<RouteMap> createState() => RouteMapState();
}

class RouteMapState extends State<RouteMap> {
  List<Float32List> coast = const [];
  double lon0 = 0, y0 = 0; // centre (longitude, Mercator y)
  double scale = 3; // pixels per degree of longitude
  bool _fitted = false;
  Size _size = Size.zero;
  double _startScale = 3;

  @override
  void initState() {
    super.initState();
    Coast.load().then((c) {
      if (mounted) setState(() => coast = c);
    });
  }

  @override
  void didUpdateWidget(RouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.waypoints.length != widget.waypoints.length && !_fitted) {
      _fit();
    }
  }

  /// Centre and zoom to show the whole route.
  void fit() => setState(_fit);

  void _fit() {
    final w = widget.waypoints;
    if (w.isEmpty || _size == Size.zero) return;
    // unwrap longitudes along the route so a Pacific crossing is not split
    final lons = <double>[w.first.lon];
    for (var i = 1; i < w.length; i++) {
      lons.add(lons.last + dLong(w[i - 1].lon, w[i].lon));
    }
    final ys = [for (final p in w) _mercY(p.lat)];
    final minX = lons.reduce(m.min),
        maxX = lons.reduce(m.max),
        minY = ys.reduce(m.min),
        maxY = ys.reduce(m.max);
    lon0 = (minX + maxX) / 2;
    y0 = (minY + maxY) / 2;
    final sx = _size.width / m.max(maxX - minX, 0.02) * 0.8,
        sy = _size.height / m.max(maxY - minY, 0.02) * 0.8;
    scale = m.min(sx, sy).clamp(_minScale, 20000.0);
    lon0 = normLon(lon0);
    _clampY();
    _fitted = true;
  }

  /// Zooming out stops when the whole world fills the frame, so the land is
  /// never drawn smaller than the frame and the map has no empty edges.
  double get _minScale => _size == Size.zero
      ? 1.0
      : m.max(1.0, m.max(_size.width / 360, _size.height / (2 * _mercMax)));
  static final double _mercMax = _mercY(84);

  /// Keeps the frame between 84 N and 84 S.
  void _clampY() {
    if (_size == Size.zero) return;
    final room = _mercMax - _size.height / 2 / scale;
    y0 = room <= 0 ? 0 : y0.clamp(-room, room);
  }

  Offset _project(double lat, double lon, Size s) {
    var dx = lon - lon0;
    dx = (dx + 180) % 360;
    if (dx < 0) dx += 360;
    dx -= 180;
    return Offset(
      s.width / 2 + dx * scale,
      s.height / 2 - (_mercY(lat) - y0) * scale,
    );
  }

  (double, double) _unproject(Offset p, Size s) {
    final lon = normLon(lon0 + (p.dx - s.width / 2) / scale);
    return (_latOf(y0 - (p.dy - s.height / 2) / scale), lon);
  }

  void _zoom(double factor, Offset focus) {
    final before = _unproject(focus, _size);
    scale = (scale * factor).clamp(_minScale, 20000.0);
    final after = _project(before.$1, before.$2, _size);
    lon0 = normLon(lon0 + (after.dx - focus.dx) / scale);
    y0 -= (after.dy - focus.dy) / scale;
    _clampY();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.lb.c;
    return LayoutBuilder(
      builder: (context, box) {
        _size = box.biggest;
        if (!_fitted && widget.waypoints.isNotEmpty) _fit();
        if (scale < _minScale) scale = _minScale;
        _clampY();
        return Listener(
          onPointerSignal: (e) {
            // The wheel zooms the map only; the page behind does not scroll with it.
            if (e is PointerScrollEvent) {
              GestureBinding.instance.pointerSignalResolver.register(e, (e) {
                if (mounted) {
                  setState(() => _zoom((e as PointerScrollEvent).scrollDelta.dy < 0 ? 1.25 : 0.8, e.localPosition));
                }
              });
            }
          },
          // The buttons lie over the map, outside its drag area, so they take the taps.
          child: Stack(
            children: [
              Positioned.fill(
                child: _gestures(
                  ClipRect(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _MapPainter(
                        this,
                        coast,
                        widget.waypoints,
                        widget.selected,
                        c.background,
                        c.textSecondary,
                        c.border,
                        c.accent,
                        c.brass,
                        c.text,
                        Color.alphaBlend(
                          c.accent.withValues(alpha: 0.16),
                          c.surface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: 8,
                child: Builder(
                  builder: (context) {
                    // light buttons with dark signs, clear on any map colour
                    final mapButton = IconButton.styleFrom(
                      backgroundColor: c.surface,
                      foregroundColor: c.text,
                      side: BorderSide(color: c.border),
                      elevation: 2,
                    );
                    return Column(
                      children: [
                        IconButton.filled(
                          style: mapButton,
                          tooltip: 'Zoom in',
                          onPressed: () => setState(
                            () => _zoom(1.6, _size.center(Offset.zero)),
                          ),
                          icon: const Icon(Icons.add),
                        ),
                        const SizedBox(height: 8),
                        IconButton.filled(
                          style: mapButton,
                          tooltip: 'Zoom out',
                          onPressed: () => setState(
                            () => _zoom(1 / 1.6, _size.center(Offset.zero)),
                          ),
                          icon: const Icon(Icons.remove),
                        ),
                        const SizedBox(height: 8),
                        IconButton.filled(
                          style: mapButton,
                          tooltip: 'Show the whole route',
                          onPressed: fit,
                          icon: const Icon(Icons.fit_screen_outlined),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Positioned(
                left: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  color: c.surface.withValues(alpha: 0.85),
                  child: Text(
                    'Overview only. Not for navigation.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _onScaleUpdate(ScaleUpdateDetails d) => setState(() {
    if (d.scale != 1) {
      _zoom(_startScale * d.scale / scale, d.localFocalPoint);
    }
    lon0 = normLon(lon0 - d.focalPointDelta.dx / scale);
    y0 += d.focalPointDelta.dy / scale;
    _clampY();
  });

  Widget _gestures(Widget child) {
    if (widget.inScroll) {
      return RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          _MapScale: GestureRecognizerFactoryWithHandlers<_MapScale>(
            _MapScale.new,
            (r) {
              r.onStart = (d) => _startScale = scale;
              r.onUpdate = _onScaleUpdate;
            },
          ),
        },
        child: child,
      );
    }
    return GestureDetector(
      onScaleStart: (d) => _startScale = scale,
      onScaleUpdate: _onScaleUpdate,
      onTapUp: widget.onTap == null
          ? null
          : (d) {
              final p = _unproject(d.localPosition, _size);
              widget.onTap!(p.$1, p.$2);
            },
      child: child,
    );
  }
}

/// Takes the finger at once, before a scrolling page can.
class _MapScale extends ScaleGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _MapPainter extends CustomPainter {
  final RouteMapState s;
  final List<Float32List> coast;
  final List<Waypoint> wps;
  final int? selected;
  final Color sea, land, grid, track, mark, ink, fill;
  _MapPainter(
    this.s,
    this.coast,
    this.wps,
    this.selected,
    this.sea,
    this.land,
    this.grid,
    this.track,
    this.mark,
    this.ink,
    this.fill,
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = sea);
    // The world repeats to the east and to the west: the frame shows the
    // degrees from [left] to [right], counted on without a break at 180.
    final half = size.width / 2 / s.scale;
    final left = s.lon0 - half, right = s.lon0 + half;
    double x(double lon) => size.width / 2 + (lon - s.lon0) * s.scale;
    double y(double lat) => size.height / 2 - (_mercY(lat) - s.y0) * s.scale;

    // land, once for every copy of the world that is in the frame
    final shape = Coast.land(coast);
    for (
      var k = ((left - 180) / 360).ceil() - 1;
      k <= ((right + 180) / 360).floor() + 1;
      k++
    ) {
      if (k * 360.0 + 180 < left || k * 360.0 - 180 > right) continue;
      canvas.save();
      canvas.translate(x(k * 360.0), size.height / 2 + s.y0 * s.scale);
      canvas.scale(s.scale, -s.scale);
      canvas.drawPath(shape, Paint()..color = fill);
      canvas.drawPath(
        shape,
        Paint()
          ..color = land.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 / s.scale,
      );
      canvas.restore();
    }

    // graticule over the land, thin
    final step = s.scale > 400
        ? 0.1
        : s.scale > 60
        ? 1.0
        : s.scale > 12
        ? 5.0
        : s.scale > 4
        ? 10.0
        : 30.0;
    final gp = Paint()
      ..color = grid.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (
      var lon = (left / step).floor() * step;
      lon <= right + step;
      lon += step
    ) {
      canvas.drawLine(Offset(x(lon), 0), Offset(x(lon), size.height), gp);
      _label(
        canvas,
        fmtLon(normLon(lon)).replaceAll("00.0'", ''),
        Offset(x(lon) + 3, 2),
      );
    }
    for (var lat = -80.0; lat <= 80; lat += step) {
      final yy = y(lat);
      if (yy < -5 || yy > size.height + 5) continue;
      canvas.drawLine(Offset(0, yy), Offset(size.width, yy), gp);
      _label(canvas, fmtLat(lat).replaceAll("00.0'", ''), Offset(2, yy + 2));
    }
    if (wps.isEmpty) return;

    // The route with its longitudes counted on from the first waypoint, so a
    // Pacific crossing is one unbroken line. Rhumb legs are straight on
    // Mercator; great circles are drawn curved.
    final line = <Offset>[
      Offset(wps[0].lon, wps[0].lat),
    ]; // (longitude counted on, latitude)
    final at = <Offset>[line[0]];
    for (var i = 1; i < wps.length; i++) {
      final a = wps[i - 1].position, b = wps[i].position;
      final pts = wps[i].leg == LegType.greatCircle
          ? gcWaypoints(a, b, m.max(greatCircle(a, b).distance / 40, 5))
          : [a, b];
      for (var k = 1; k < pts.length; k++) {
        line.add(
          Offset(line.last.dx + dLong(pts[k - 1].lon, pts[k].lon), pts[k].lat),
        );
      }
      at.add(line.last);
    }
    final minLon = line.map((p) => p.dx).reduce(m.min),
        maxLon = line.map((p) => p.dx).reduce(m.max);
    final tp = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round;
    for (
      var k = ((left - maxLon) / 360).ceil();
      k <= ((right - minLon) / 360).floor();
      k++
    ) {
      final path = Path()..moveTo(x(line[0].dx + k * 360), y(line[0].dy));
      for (final p in line.skip(1)) {
        path.lineTo(x(p.dx + k * 360), y(p.dy));
      }
      canvas.drawPath(path, tp);
      Offset? lastLabel;
      for (final (i, w) in wps.indexed) {
        final o = Offset(x(at[i].dx + k * 360), y(at[i].dy));
        if (o.dx < -60 || o.dx > size.width + 60) continue;
        final sel = i == selected;
        canvas.drawCircle(o, sel ? 8 : 5, Paint()..color = sel ? mark : track);
        canvas.drawCircle(
          o,
          sel ? 8 : 5,
          Paint()
            ..color = sea
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        // label only when clear of the last label, so harbour waypoints do not pile up
        final end = Offset(x(at.last.dx + k * 360), y(at.last.dy));
        final clear = (lastLabel == null || (o - lastLabel).distance > 46) && (o - end).distance > 46;
        if (sel || i == 0 || i == wps.length - 1 || clear) {
          _label(
            canvas,
            '${i + 1} ${w.name}',
            o + const Offset(9, -7),
            strong: true,
          );
          lastLabel = o;
        }
      }
    }
  }

  void _label(Canvas canvas, String text, Offset at, {bool strong = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: strong ? ink : land,
          fontSize: 14,
          fontFamily: 'IBM Plex Sans',
          fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(_MapPainter o) => true;
}
