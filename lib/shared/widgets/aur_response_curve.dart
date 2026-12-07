import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/theme/aur_colors.dart';

/// A compact, smoothed EQ response curve used in Sound and Equalizer.
class AurResponseCurve extends StatelessWidget {
  const AurResponseCurve({
    super.key,
    required this.values,
    this.height = 92,
    this.color,
    this.showGrid = true,
    this.filled = true,
  });

  final List<double> values;
  final double height;
  final Color? color;
  final bool showGrid;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _CurvePainter(
          values: values,
          color: color ?? aur.brass,
          gridColor: aur.hairline,
          showGrid: showGrid,
          filled: filled,
        ),
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  const _CurvePainter({
    required this.values,
    required this.color,
    required this.gridColor,
    required this.showGrid,
    required this.filled,
  });

  final List<double> values;
  final Color color;
  final Color gridColor;
  final bool showGrid;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    if (showGrid) {
      final gridPaint = Paint()
        ..color = gridColor.withValues(alpha: 0.55)
        ..strokeWidth = 0.6;
      for (var i = 1; i < 4; i++) {
        final y = size.height * i / 4;
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }
      for (var i = 1; i < 6; i++) {
        final x = size.width * i / 6;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      }
    }

    if (values.isEmpty) return;
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1 ? size.width / 2 : size.width * i / (values.length - 1);
      final normalized = (values[i].clamp(-6.0, 6.0)) / 6.0;
      final y = size.height / 2 - normalized * size.height * 0.36;
      points.add(Offset(x, y));
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final midX = (previous.dx + current.dx) / 2;
      path.cubicTo(midX, previous.dy, midX, current.dy, current.dx, current.dy);
    }

    if (filled) {
      final fillPath = Path.from(path)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.16), color.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawPath(fillPath, fillPaint);
    }

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        colors: [color.withValues(alpha: 0.55), color, color.withValues(alpha: 0.55)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(path, linePaint);

    final dotPaint = Paint()..color = color.withValues(alpha: 0.9);
    for (var i = 0; i < points.length; i++) {
      if (values.length > 8 && i.isOdd) continue;
      canvas.drawCircle(points[i], values.length > 8 ? 1.4 : 2.0, dotPaint);
    }

    final baseline = Paint()
      ..color = color.withValues(alpha: 0.18)
      ..strokeWidth = 0.8;
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), baseline);
  }

  @override
  bool shouldRepaint(covariant _CurvePainter oldDelegate) {
    return !listEquals(oldDelegate.values, values) || oldDelegate.color != color;
  }
}
