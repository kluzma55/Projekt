import 'package:flutter/material.dart';

/// Paints slanted over-goal stripes over `[0..overProgress]` inside a linear
/// progress bar, strictly clipped within the rounded bar segment.
class LinearOverGoalStripePainter extends CustomPainter {
  final double overProgress;
  final Color stripeColor;

  const LinearOverGoalStripePainter({
    required this.overProgress,
    required this.stripeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final clamped = overProgress.clamp(0.0, 1.0);
    if (clamped <= 0 || size.width <= 0 || size.height <= 0) return;

    final overWidth = size.width * clamped;
    final clipRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, overWidth, size.height),
      Radius.circular(size.height / 2),
    );

    canvas.save();
    canvas.clipRRect(clipRRect);

    final stripePaint = Paint()
      ..color = stripeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.butt;

    const stepX = 6.5;
    const slantDx = 5.0;
    for (double x = -slantDx; x <= overWidth + slantDx; x += stepX) {
      canvas.drawLine(
        Offset(x, size.height + 2),
        Offset(x + slantDx, -2),
        stripePaint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant LinearOverGoalStripePainter oldDelegate) =>
      oldDelegate.overProgress != overProgress ||
      oldDelegate.stripeColor != stripeColor;
}
