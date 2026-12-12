import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'overview_stat_widgets.dart';

/// Numeric month labels for a calendar-year chart. The plot owns the date scale.
class YearAxisLabels extends StatelessWidget {
  const YearAxisLabels({super.key});

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    return LayoutBuilder(
      builder: (context, constraints) {
        final monthWidth = constraints.maxWidth / 12;
        final step = scale <= 1 || monthWidth <= 0
            ? 1
            : math.min(12, (16 * scale / monthWidth).ceil());
        final labelWidth = monthWidth * step;
        return Stack(
          children: [
            for (var month = 1; month <= 12; month += step)
              Positioned(
                left: ((month - .5) * monthWidth - labelWidth / 2).clamp(
                  0.0,
                  math.max(0.0, constraints.maxWidth - labelWidth),
                ),
                width: labelWidth,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('$month', style: OverviewStyles.chartLabel),
                ),
              ),
          ],
        );
      },
    );
  }
}
