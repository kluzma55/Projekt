import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_colors.dart';

/// A horizontal reference line. Its y position always comes from the chart's
/// value scale, while the dash pattern and phase distinguish nearby lines.
class ChartGoalLine {
  const ChartGoalLine({
    required this.value,
    required this.label,
    required this.color,
    this.dash = 9,
    this.gap = 12,
    this.phase = 0,
  });

  final double value;
  final String label;
  final Color color;
  final double dash;
  final double gap;
  final double phase;

  static const double strokeWidth = 2.5;

  void paint(Canvas canvas, double width, double y) {
    final outline = Paint()
      ..color = AppColors.background
      ..strokeWidth = 4.5;
    final stroke = Paint()
      ..color = color
      ..strokeWidth = strokeWidth;
    for (var start = phase - dash - gap; start < width; start += dash + gap) {
      if (start + dash <= 0) continue;
      final a = Offset(math.max(0, start), y);
      final b = Offset(math.min(width, start + dash), y);
      canvas.drawLine(a, b, outline);
      canvas.drawLine(a, b, stroke);
    }
  }
}

class ChartGoalSwatch extends StatelessWidget {
  const ChartGoalSwatch({super.key, required this.line});

  final ChartGoalLine line;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(25, 10), painter: _GoalSwatchPainter(line));
}

class _GoalSwatchPainter extends CustomPainter {
  const _GoalSwatchPainter(this.line);

  final ChartGoalLine line;

  @override
  void paint(Canvas canvas, Size size) =>
      line.paint(canvas, size.width, size.height / 2);

  @override
  bool shouldRepaint(_GoalSwatchPainter oldDelegate) =>
      oldDelegate.line != line;
}
