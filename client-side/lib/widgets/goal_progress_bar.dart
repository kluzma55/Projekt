import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'linear_over_goal_stripe_painter.dart';

class GoalProgressBar extends StatelessWidget {
  const GoalProgressBar({
    super.key,
    required this.fraction,
    required this.color,
    required this.stripeColor,
    this.secondaryColor,
    this.primaryShare = 1,
  });

  final double fraction;
  final Color color;
  final Color stripeColor;
  final Color? secondaryColor;
  final double primaryShare;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: SizedBox(
      height: 7,
      child: secondaryColor != null
          ? LayoutBuilder(
              builder: (_, constraints) => _segmented(constraints.maxWidth),
            )
          : fraction <= 1
          ? LinearProgressIndicator(
              value: fraction.clamp(0, 1),
              backgroundColor: AppColors.progressTrack,
              valueColor: AlwaysStoppedAnimation(color),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final divider = constraints.maxWidth >= 2 ? 2.0 : 0.0;
                final width = constraints.maxWidth - divider;
                final minimumTail = (width / 2).clamp(0.0, 10.0);
                final overflow = (width * (1 - 1 / fraction)).clamp(
                  minimumTail,
                  width,
                );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: ColoredBox(color: color)),
                    SizedBox(
                      width: divider,
                      child: const ColoredBox(color: AppColors.background),
                    ),
                    SizedBox(
                      width: overflow,
                      child: ColoredBox(
                        color: Color.alphaBlend(
                          color.withValues(alpha: .28),
                          AppColors.background,
                        ),
                        child: CustomPaint(
                          painter: LinearOverGoalStripePainter(
                            overProgress: 1,
                            stripeColor: stripeColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    ),
  );

  Widget _segmented(double width) {
    final over = fraction > 1;
    final divider = over && width >= 2 ? 2.0 : 0.0;
    final available = width - divider;
    final overflow = over
        ? (available * (1 - 1 / fraction)).clamp(
            (available / 2).clamp(0.0, 10.0),
            available,
          )
        : 0.0;
    final base = over ? available - overflow : width * fraction.clamp(0.0, 1.0);
    final water = (base + overflow) * primaryShare.clamp(0.0, 1.0);

    Widget segment(double size, double waterSize, {bool striped = false}) {
      final first = waterSize.clamp(0.0, size);
      Color fill(Color input) => striped
          ? Color.alphaBlend(input.withValues(alpha: .28), AppColors.background)
          : input;
      return SizedBox(
        width: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: first,
                  child: ColoredBox(color: fill(color)),
                ),
                Expanded(child: ColoredBox(color: fill(secondaryColor!))),
              ],
            ),
            if (striped)
              CustomPaint(
                painter: LinearOverGoalStripePainter(
                  overProgress: 1,
                  stripeColor: stripeColor,
                ),
              ),
          ],
        ),
      );
    }

    return ColoredBox(
      color: AppColors.progressTrack,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          segment(base, water),
          if (over) ...[
            SizedBox(
              width: divider,
              child: const ColoredBox(color: AppColors.background),
            ),
            segment(overflow, water - base, striped: true),
          ],
        ],
      ),
    );
  }
}
