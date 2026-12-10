import 'dart:math' as math;
import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Concentric dual ring for daily intake (calories + fluids).
class IntakeRingsWidget extends StatelessWidget {
  final double eatenKcal;
  final double goalKcal;
  final double waterLiters;
  final double otherDrinksLiters;
  final double goalLiters;

  const IntakeRingsWidget({
    super.key,
    required this.eatenKcal,
    required this.goalKcal,
    required this.waterLiters,
    required this.otherDrinksLiters,
    required this.goalLiters,
  });

  /// Computes normalized ring fill fractions (`0.0..1.0`) and center delta
  /// values for calories. When `eatenKcal` rounds above `goalKcal` (with a
  /// positive goal), [isOverGoal] is `true`, [baseProgress] is `1.0`, and
  /// [overProgress] represents the excess fraction over [goalKcal] clamped to
  /// `0.0..1.0`.
  static ({
    double baseProgress,
    double overProgress,
    int deltaKcal,
    bool isOverGoal,
  }) computeCalorieProgress({
    required double eatenKcal,
    required double goalKcal,
  }) {
    final safeEaten = eatenKcal > 0 ? eatenKcal : 0.0;
    final safeGoal = goalKcal > 0 ? goalKcal : 0.0;
    if (safeGoal <= 0) {
      return (
        baseProgress: 0.0,
        overProgress: 0.0,
        deltaKcal: 0,
        isOverGoal: false,
      );
    }

    final eatenRounded = safeEaten.round();
    final goalRounded = safeGoal.round();
    if (eatenRounded > goalRounded) {
      return (
        baseProgress: 1.0,
        overProgress: ((safeEaten - safeGoal) / safeGoal).clamp(0.0, 1.0),
        deltaKcal: eatenRounded - goalRounded,
        isOverGoal: true,
      );
    }

    return (
      baseProgress: (safeEaten / safeGoal).clamp(0.0, 1.0),
      overProgress: 0.0,
      deltaKcal: (goalRounded - eatenRounded).clamp(0, goalRounded),
      isOverGoal: false,
    );
  }

  /// Computes normalized ring fill fractions (`0.0..1.0`) for pure water and
  /// other drinks. Below/at [goalLiters], fractions are relative to the goal;
  /// above [goalLiters], fractions scale relative to total intake so the full
  /// ring preserves the true water-to-other ratio.
  static ({double waterProgress, double otherProgress}) computeDrinkSegments({
    required double waterLiters,
    required double otherDrinksLiters,
    required double goalLiters,
  }) {
    final safeWater = waterLiters > 0 ? waterLiters : 0.0;
    final safeOther = otherDrinksLiters > 0 ? otherDrinksLiters : 0.0;
    final safeGoal = goalLiters > 0 ? goalLiters : 0.0;
    final totalDrinks = safeWater + safeOther;
    final denominator = math.max(safeGoal, totalDrinks);

    if (denominator <= 0) {
      return (waterProgress: 0.0, otherProgress: 0.0);
    }

    return (
      waterProgress: (safeWater / denominator).clamp(0.0, 1.0),
      otherProgress: (safeOther / denominator).clamp(0.0, 1.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final calorieProgress = computeCalorieProgress(
      eatenKcal: eatenKcal,
      goalKcal: goalKcal,
    );
    final drinkSegments = computeDrinkSegments(
      waterLiters: waterLiters,
      otherDrinksLiters: otherDrinksLiters,
      goalLiters: goalLiters,
    );

    return SizedBox(
      width: 132,
      height: 132,
      child: CustomPaint(
        painter: _IntakeRingsPainter(
          kcalProgress: calorieProgress.baseProgress,
          kcalOverProgress: calorieProgress.overProgress,
          waterProgress: drinkSegments.waterProgress,
          otherProgress: drinkSegments.otherProgress,
        ),
        child: _RingCenterMetric(
          valueText: calorieProgress.isOverGoal
              ? '+${calorieProgress.deltaKcal}'
              : '${calorieProgress.deltaKcal}',
          labelText: calorieProgress.isOverGoal ? 'přes cíl' : 'kcal zbývá',
        ),
      ),
    );
  }
}

class _IntakeRingsPainter extends CustomPainter {
  final double kcalProgress;
  final double kcalOverProgress;
  final double waterProgress;
  final double otherProgress;

  _IntakeRingsPainter({
    required this.kcalProgress,
    required this.kcalOverProgress,
    required this.waterProgress,
    required this.otherProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const startAngle = -math.pi / 2;

    // 1. Outer ring (Calories)
    const outerStroke = 8.5;
    final outerRadius = (size.width - outerStroke) / 2;
    final outerRect = Rect.fromCircle(center: center, radius: outerRadius);

    final trackPaint = Paint()
      ..color = AppColors.ringTrack
      ..style = PaintingStyle.stroke
      ..strokeWidth = outerStroke
      ..strokeCap = StrokeCap.round;

    final kcalPaint = Paint()
      ..color = AppColors.calorieRingGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = outerStroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, outerRadius, trackPaint);
    if (kcalProgress > 0) {
      if (kcalProgress >= 0.9999) {
        canvas.drawCircle(center, outerRadius, kcalPaint);
      } else {
        canvas.drawArc(
          outerRect,
          startAngle,
          2 * math.pi * kcalProgress,
          false,
          kcalPaint,
        );
      }
    }

    if (kcalOverProgress > 0) {
      _paintStripedArc(
        canvas: canvas,
        size: size,
        center: center,
        radius: outerRadius,
        strokeWidth: outerStroke,
        baseColor: AppColors.calorieRingGreen,
        stripeColor: AppColors.green,
        arcStart: startAngle,
        arcSweep: 2 * math.pi * kcalOverProgress,
        isFullCircle: kcalOverProgress >= 0.9999,
      );
    }

    // 2. Inner ring (Fluids: water + other drinks)
    const innerStroke = 7.5;
    final innerRadius = outerRadius - 14;
    _paintDualSegmentRing(
      canvas: canvas,
      size: size,
      center: center,
      radius: innerRadius,
      strokeWidth: innerStroke,
      firstColor: AppColors.waterBlue,
      firstProgress: waterProgress,
      secondColor: AppColors.lightBlue,
      secondProgress: otherProgress,
    );
  }

  @override
  bool shouldRepaint(covariant _IntakeRingsPainter oldDelegate) =>
      oldDelegate.kcalProgress != kcalProgress ||
      oldDelegate.kcalOverProgress != kcalOverProgress ||
      oldDelegate.waterProgress != waterProgress ||
      oldDelegate.otherProgress != otherProgress;
}

/// Dual-color ring for daily expenditure (basal metabolism + activities).
class ExpenditureRingWidget extends StatelessWidget {
  final double basalKcal;
  final double activityKcal;
  final double goalKcal;

  const ExpenditureRingWidget({
    super.key,
    required this.basalKcal,
    required this.activityKcal,
    required this.goalKcal,
  });

  @override
  Widget build(BuildContext context) {
    final totalOut = basalKcal + activityKcal;
    final calorieProgress = IntakeRingsWidget.computeCalorieProgress(
      eatenKcal: totalOut,
      goalKcal: goalKcal,
    );

    return SizedBox(
      width: 132,
      height: 132,
      child: CustomPaint(
        painter: _ExpenditureRingPainter(
          basalProgress: goalKcal > 0 ? (basalKcal / goalKcal).clamp(0.0, 1.0) : 0,
          activityProgress: goalKcal > 0 ? (activityKcal / goalKcal).clamp(0.0, 1.0) : 0,
          overProgress: calorieProgress.overProgress,
        ),
        child: _RingCenterMetric(
          valueText: calorieProgress.isOverGoal
              ? '+${calorieProgress.deltaKcal}'
              : '${calorieProgress.deltaKcal}',
          labelText: calorieProgress.isOverGoal ? 'přes cíl' : 'kcal zbývá',
        ),
      ),
    );
  }
}

class _RingCenterMetric extends StatelessWidget {
  final String valueText;
  final String labelText;

  const _RingCenterMetric({
    required this.valueText,
    required this.labelText,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 74,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                valueText,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.summaryText,
                  height: 1.1,
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                labelText,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.summaryMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpenditureRingPainter extends CustomPainter {
  final double basalProgress;
  final double activityProgress;
  final double overProgress;

  _ExpenditureRingPainter({
    required this.basalProgress,
    required this.activityProgress,
    required this.overProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 9.5;
    final radius = (size.width - stroke) / 2;

    _paintDualSegmentRing(
      canvas: canvas,
      size: size,
      center: center,
      radius: radius,
      strokeWidth: stroke,
      firstColor: AppColors.activityAmber,
      firstProgress: basalProgress,
      secondColor: AppColors.activityRed,
      secondProgress: activityProgress,
    );

    if (overProgress > 0) {
      final layerBounds = Rect.fromLTWH(0, 0, size.width, size.height);
      final isFullCircle = overProgress >= 0.9999;

      // Paint striped copies of the same segments so each segment's stripes stay
      // strictly clipped to its own rounded cap (including activity's 12:00 cap).
      if (!isFullCircle) {
        canvas.saveLayer(layerBounds, Paint());
      }

      _paintDualSegmentRing(
        canvas: canvas,
        size: size,
        center: center,
        radius: radius,
        strokeWidth: stroke,
        includeTrack: false,
        firstColor: AppColors.activityAmber,
        firstProgress: basalProgress,
        firstStripeColor: AppColors.activityRed,
        secondColor: AppColors.activityRed,
        secondProgress: activityProgress,
        secondStripeColor: AppColors.activityOverRed,
        secondStripeEndProgress: overProgress,
      );

      if (!isFullCircle) {
        canvas.saveLayer(layerBounds, Paint()..blendMode = BlendMode.dstIn);
        const startAngle = -math.pi / 2;
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          startAngle,
          2 * math.pi * overProgress,
          false,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeCap = StrokeCap.round,
        );
        canvas.restore();
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ExpenditureRingPainter oldDelegate) =>
      oldDelegate.basalProgress != basalProgress ||
      oldDelegate.activityProgress != activityProgress ||
      oldDelegate.overProgress != overProgress;
}

/// Paints a circular track and up to two sequential progress segments with
/// rounded caps. When [firstStripeColor] or [secondStripeColor] is given, each
/// segment is painted with `BlendMode.srcATop` diagonal stripes strictly
/// clipped inside that segment's own stroke.
///
/// When [secondStripeEndProgress] is set (normalized `0.0..1.0` clockwise from
/// 12 o'clock), stripes on [secondColor] are painted only across
/// `[firstProgress..secondStripeEndProgress]`, keeping the end of the second
/// segment solid until overflow actually wraps back into it.
void _paintDualSegmentRing({
  required Canvas canvas,
  required Size size,
  required Offset center,
  required double radius,
  required double strokeWidth,
  bool includeTrack = true,
  required Color firstColor,
  required double firstProgress,
  Color? firstStripeColor,
  required Color secondColor,
  required double secondProgress,
  Color? secondStripeColor,
  double? secondStripeEndProgress,
}) {
  const startAngle = -math.pi / 2;
  final rect = Rect.fromCircle(center: center, radius: radius);

  if (includeTrack) {
    final trackPaint = Paint()
      ..color = AppColors.ringTrack
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);
  }

  final first = firstProgress.clamp(0.0, 1.0);
  final remaining = (1.0 - first).clamp(0.0, 1.0);
  final second = secondProgress.clamp(0.0, remaining);

  Paint roundStrokePaint(Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.round;

  void drawSegment(
    double arcStart,
    double arcSweep,
    Color baseColor,
    Color? stripeColor, {
    bool isFullCircle = false,
  }) {
    if (stripeColor != null) {
      _paintStripedArc(
        canvas: canvas,
        size: size,
        center: center,
        radius: radius,
        strokeWidth: strokeWidth,
        baseColor: baseColor,
        stripeColor: stripeColor,
        arcStart: arcStart,
        arcSweep: arcSweep,
        isFullCircle: isFullCircle,
      );
      return;
    }

    final paint = roundStrokePaint(baseColor);
    if (isFullCircle) {
      canvas.drawCircle(center, radius, paint);
    } else {
      canvas.drawArc(rect, arcStart, arcSweep, false, paint);
    }
  }

  if (first > 0 && second <= 0) {
    drawSegment(
      startAngle,
      2 * math.pi * first,
      firstColor,
      firstStripeColor,
      isFullCircle: first >= 0.9999,
    );
    return;
  }

  if (second > 0 && first <= 0) {
    drawSegment(
      startAngle,
      2 * math.pi * second,
      secondColor,
      secondStripeColor,
      isFullCircle: second >= 0.9999,
    );
    return;
  }

  if (first <= 0 && second <= 0) return;

  final firstSweep = 2 * math.pi * first;
  final secondSweep = 2 * math.pi * second;
  final secondStart = startAngle + firstSweep;
  final capAngle = math.asin(((strokeWidth / 2) / radius).clamp(0.0, 1.0));

  void drawSecondSegment() {
    if (secondStripeColor == null || secondStripeEndProgress == null) {
      drawSegment(secondStart, secondSweep, secondColor, secondStripeColor);
      return;
    }
    final limit = secondStripeEndProgress.clamp(0.0, 1.0);
    if (limit >= first + second - 0.0001) {
      drawSegment(secondStart, secondSweep, secondColor, secondStripeColor);
      return;
    }
    // Draw the full second segment solid so its 12 o'clock wrap cap stays
    // unstriped, then overlay stripes only up to [limit] if overflow reached it.
    drawSegment(secondStart, secondSweep, secondColor, null);
    if (limit > first) {
      drawSegment(
        secondStart,
        2 * math.pi * (limit - first),
        secondColor,
        secondStripeColor,
      );
    }
  }

  if (firstSweep > 2 * capAngle) {
    final halfSweep = firstSweep / 2;
    drawSegment(startAngle, halfSweep, firstColor, firstStripeColor);
    drawSecondSegment();
    drawSegment(
      startAngle + halfSweep,
      firstSweep - halfSweep,
      firstColor,
      firstStripeColor,
    );
  } else {
    drawSegment(startAngle, firstSweep, firstColor, firstStripeColor);
    drawSecondSegment();
    final junctionCenter = Offset(
      center.dx + radius * math.cos(secondStart),
      center.dy + radius * math.sin(secondStart),
    );
    _paintStripedDot(
      canvas: canvas,
      size: size,
      ringCenter: center,
      dotCenter: junctionCenter,
      radius: radius,
      strokeWidth: strokeWidth,
      baseColor: firstColor,
      stripeColor: firstStripeColor,
    );
  }
}

/// Paints an arc (or full circle) in [baseColor] and overlays slanted
/// [stripeColor] lines clipped strictly to the arc's stroke via `srcATop`.
void _paintStripedArc({
  required Canvas canvas,
  required Size size,
  required Offset center,
  required double radius,
  required double strokeWidth,
  required Color baseColor,
  required Color stripeColor,
  required double arcStart,
  required double arcSweep,
  bool isFullCircle = false,
}) {
  final layerBounds = Rect.fromLTWH(0, 0, size.width, size.height);
  final rect = Rect.fromCircle(center: center, radius: radius);

  canvas.saveLayer(layerBounds, Paint());

  final basePaint = Paint()
    ..color = baseColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth
    ..strokeCap = isFullCircle ? StrokeCap.butt : StrokeCap.round;

  if (isFullCircle) {
    canvas.drawCircle(center, radius, basePaint);
  } else {
    canvas.drawArc(rect, arcStart, arcSweep, false, basePaint);
  }

  _drawAlignedRingStripes(
    canvas: canvas,
    ringCenter: center,
    radius: radius,
    strokeWidth: strokeWidth,
    stripeColor: stripeColor,
  );

  canvas.restore();
}

void _paintStripedDot({
  required Canvas canvas,
  required Size size,
  required Offset ringCenter,
  required Offset dotCenter,
  required double radius,
  required double strokeWidth,
  required Color baseColor,
  Color? stripeColor,
}) {
  if (stripeColor == null) {
    canvas.drawCircle(dotCenter, strokeWidth / 2, Paint()..color = baseColor);
    return;
  }

  final layerBounds = Rect.fromLTWH(0, 0, size.width, size.height);
  canvas.saveLayer(layerBounds, Paint());
  canvas.drawCircle(dotCenter, strokeWidth / 2, Paint()..color = baseColor);
  _drawAlignedRingStripes(
    canvas: canvas,
    ringCenter: ringCenter,
    radius: radius,
    strokeWidth: strokeWidth,
    stripeColor: stripeColor,
  );
  canvas.restore();
}

void _drawAlignedRingStripes({
  required Canvas canvas,
  required Offset ringCenter,
  required double radius,
  required double strokeWidth,
  required Color stripeColor,
}) {
  final stripePaint = Paint()
    ..color = stripeColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.4
    ..strokeCap = StrokeCap.butt
    ..blendMode = BlendMode.srcATop;

  const stripeCount = 44;
  const stepAngle = (2 * math.pi) / stripeCount;
  const slantAngle = 0.08;
  const startAngle = -math.pi / 2;
  final innerStripeR = radius - strokeWidth / 2 - 2;
  final outerStripeR = radius + strokeWidth / 2 + 2;

  for (int i = 0; i < stripeCount; i++) {
    final angle = startAngle + i * stepAngle;
    final p1 = Offset(
      ringCenter.dx + innerStripeR * math.cos(angle - slantAngle),
      ringCenter.dy + innerStripeR * math.sin(angle - slantAngle),
    );
    final p2 = Offset(
      ringCenter.dx + outerStripeR * math.cos(angle + slantAngle),
      ringCenter.dy + outerStripeR * math.sin(angle + slantAngle),
    );
    canvas.drawLine(p1, p2, stripePaint);
  }
}