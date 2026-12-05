// Draws the PassPlan icon at all sizes into test/goldens/icon_<size>.png.
import 'dart:math' as m;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class NavbookIcon extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, ctr = Offset(w / 2, w / 2);
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(w * 0.2)), Paint()..color = const Color(0xFF00695C));
    // compass ring
    c.drawCircle(ctr, w * 0.33, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.035
      ..color = Colors.white);
    // ticks every 45°
    for (var i = 0; i < 8; i++) {
      final a = i * m.pi / 4;
      final r1 = w * (i.isEven ? 0.20 : 0.25), r2 = w * 0.31;
      c.drawLine(ctr + Offset(m.sin(a) * r1, -m.cos(a) * r1), ctr + Offset(m.sin(a) * r2, -m.cos(a) * r2), Paint()
        ..strokeWidth = w * 0.025
        ..color = Colors.white);
    }
    // needle: brass north, white south
    Path half(double dir) => Path()
      ..moveTo(ctr.dx, ctr.dy - dir * w * 0.40)
      ..lineTo(ctr.dx + w * 0.075, ctr.dy)
      ..lineTo(ctr.dx - w * 0.075, ctr.dy)
      ..close();
    c.drawPath(half(1), Paint()..color = const Color(0xFFD4A649));
    c.drawPath(half(-1), Paint()..color = Colors.white);
    c.drawCircle(ctr, w * 0.035, Paint()..color = const Color(0xFF00695C));
  }

  @override
  bool shouldRepaint(_) => false;
}

void main() {
  for (final size in [16, 24, 32, 48, 64, 72, 96, 128, 144, 192, 256, 1024]) {
    testWidgets('icon $size', (tester) async {
      tester.view.physicalSize = Size(size.toDouble(), size.toDouble());
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: RepaintBoundary(child: SizedBox(width: size.toDouble(), height: size.toDouble(), child: CustomPaint(painter: NavbookIcon())))),
      ));
      await expectLater(find.byType(RepaintBoundary).first, matchesGoldenFile('goldens/icon_$size.png'));
    });
  }
}
