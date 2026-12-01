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
    final remainingKcal = (goalKcal - eatenKcal).clamp(0, goalKcal).round();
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
          kcalProgress: goalKcal > 0 ? (eatenKcal / goalKcal).clamp(0.0, 1.0) : 0,
          waterProgress: drinkSegments.waterProgress,
          otherProgress: drinkSegments.otherProgress,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$remainingKcal',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.summaryText,
                  height: 1.1,
                ),
              ),
              const Text(
                'kcal zbývá',
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.summaryMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IntakeRingsPainter extends CustomPainter {
  final double kcalProgress;
  final double waterProgress;
  final double otherProgress;

  _IntakeRingsPainter({
    required this.kcalProgress,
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
      ..color = AppColors.green
      ..style = PaintingStyle.stroke
      ..strokeWidth = outerStroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, outerRadius, trackPaint);
    if (kcalProgress > 0) {
      canvas.drawArc(outerRect, startAngle, 2 * math.pi * kcalProgress, false, kcalPaint);
    }

    // 2. Inner ring (Fluids: water + other drinks)
    const innerStroke = 7.5;
    final innerRadius = outerRadius - 14;
    final innerRect = Rect.fromCircle(center: center, radius: innerRadius);

    final innerTrackPaint = Paint()
      ..color = AppColors.ringTrack
      ..style = PaintingStyle.stroke
      ..strokeWidth = innerStroke
      ..strokeCap = StrokeCap.round;

    final waterPaint = Paint()
      ..color = AppColors.waterBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = innerStroke
      ..strokeCap = StrokeCap.butt;

    final otherPaint = Paint()
      ..color = AppColors.lightBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = innerStroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawCircle(center, innerRadius, innerTrackPaint);

    final waterSweep = 2 * math.pi * waterProgress;
    final totalAllowed = (1.0 - waterProgress).clamp(0.0, 1.0);
    final otherSweep = 2 * math.pi * otherProgress.clamp(0.0, totalAllowed);

    if (waterSweep > 0) {
      canvas.drawArc(innerRect, startAngle, waterSweep, false, waterPaint);
    }
    if (otherSweep > 0) {
      canvas.drawArc(innerRect, startAngle + waterSweep, otherSweep, false, otherPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _IntakeRingsPainter oldDelegate) =>
      oldDelegate.kcalProgress != kcalProgress ||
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
    final remainingKcal = (goalKcal - totalOut).clamp(0, goalKcal).round();

    return SizedBox(
      width: 132,
      height: 132,
      child: CustomPaint(
        painter: _ExpenditureRingPainter(
          basalProgress: goalKcal > 0 ? (basalKcal / goalKcal).clamp(0.0, 1.0) : 0,
          activityProgress: goalKcal > 0 ? (activityKcal / goalKcal).clamp(0.0, 1.0) : 0,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$remainingKcal',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.summaryText,
                  height: 1.1,
                ),
              ),
              const Text(
                'kcal zbývá',
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.summaryMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExpenditureRingPainter extends CustomPainter {
  final double basalProgress;
  final double activityProgress;

  _ExpenditureRingPainter({
    required this.basalProgress,
    required this.activityProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 9.5;
    final radius = (size.width - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const startAngle = -math.pi / 2;

    final trackPaint = Paint()
      ..color = AppColors.ringTrack
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    final basalPaint = Paint()
      ..color = AppColors.activityAmber
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    final activityPaint = Paint()
      ..color = AppColors.activityRed
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawCircle(center, radius, trackPaint);

    final basalSweep = 2 * math.pi * basalProgress;
    final remainingFraction = (1.0 - basalProgress).clamp(0.0, 1.0);
    final activitySweep = 2 * math.pi * activityProgress.clamp(0.0, remainingFraction);

    if (basalSweep > 0) {
      canvas.drawArc(rect, startAngle, basalSweep, false, basalPaint);
    }
    if (activitySweep > 0) {
      canvas.drawArc(rect, startAngle + basalSweep, activitySweep, false, activityPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ExpenditureRingPainter oldDelegate) =>
      oldDelegate.basalProgress != basalProgress ||
      oldDelegate.activityProgress != activityProgress;
}