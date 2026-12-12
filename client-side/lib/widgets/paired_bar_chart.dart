import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'chart_goal_line.dart';
import 'overview_stat_widgets.dart';
import 'year_axis_labels.dart';

typedef BarPair = ({double? first, double? second, String? tick, String label});

class BarChartScale {
  BarChartScale(
    Iterable<double> values, {
    double minimumStep = 100,
    bool dense = false,
  }) {
    final peak = values.fold(dense ? minimumStep : 0.0, math.max);
    if (dense) {
      final rough = peak / 5;
      final magnitude = math.pow(10, (math.log(rough) / math.ln10).floor());
      final step =
          [
            1,
            1.25,
            1.5,
            2,
            2.5,
            3,
            5,
            6,
            7.5,
            8,
            10,
          ].firstWhere((factor) => factor * magnitude >= rough) *
          magnitude;
      ticks = [
        for (var index = 0; index <= (peak / step).ceil(); index++)
          index * step.toDouble(),
      ];
      return;
    }
    final rough = math.max(minimumStep, peak / 3);
    final magnitude = math.pow(10, (math.log(rough) / math.ln10).floor());
    final step =
        [1, 2, 5, 10].firstWhere((factor) => factor * magnitude >= rough) *
        magnitude;
    ticks = [
      for (var index = 0; index <= math.max(1, (peak / step).ceil()); index++)
        index * step.toDouble(),
    ];
  }

  late final List<double> ticks;
  double get maximum => ticks.last;
}

class PairedBarChart extends StatelessWidget {
  const PairedBarChart({
    super.key,
    required this.groups,
    required this.firstColor,
    required this.secondColor,
    required this.goals,
    required this.tickLabel,
    required this.onSelect,
    this.selected,
    this.monthNumbers = false,
    this.minimumGroupWidth = 26,
    this.minimumTickStep = 100,
    this.thirdValues,
    this.thirdColor,
    this.stacked = false,
    this.singleSeries = false,
    this.denseYAxis = false,
  }) : assert((thirdValues == null) == (thirdColor == null)),
       assert(!stacked || thirdValues == null);

  final List<BarPair> groups;
  final Color firstColor;
  final Color secondColor;
  final List<ChartGoalLine> goals;
  final String Function(double) tickLabel;
  final ValueChanged<int> onSelect;
  final int? selected;
  final bool monthNumbers;
  final double minimumGroupWidth;
  final double minimumTickStep;
  final List<double?>? thirdValues;
  final Color? thirdColor;
  final bool stacked;
  final bool singleSeries;
  final bool denseYAxis;

  BarChartScale get scale => _scale(dense: denseYAxis);

  BarChartScale _scale({required bool dense}) => BarChartScale(
    [
      for (final group in groups)
        if (stacked)
          (group.first ?? 0) + (group.second ?? 0)
        else ...[
          ?group.first,
          ?group.second,
        ],
      ...(thirdValues ?? const <double?>[]).nonNulls,
      for (final goal in goals) goal.value,
    ],
    minimumStep: minimumTickStep,
    dense: dense,
  );

  @override
  Widget build(BuildContext context) {
    final fontScale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final plotHeight = math.max(76.0, 48 * fontScale);
    final preferredScale = scale;
    final axis =
        denseYAxis &&
            plotHeight / (preferredScale.ticks.length - 1) < 14 * fontScale
        ? _scale(dense: false)
        : preferredScale;
    final axisHeight = 24 * fontScale;
    final inset = 9 * fontScale;

    return LayoutBuilder(
      builder: (context, constraints) {
        final fitGroups = minimumGroupWidth == 0;
        final gutter = math.min(
          47 * fontScale,
          constraints.maxWidth * (fitGroups ? .23 : 1 / 3),
        );
        final plotWidth = math.max(
          constraints.maxWidth - gutter,
          groups.length * minimumGroupWidth,
        );
        final groupWidth = plotWidth / groups.length;
        final tickWidth = groupWidth;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: inset + plotHeight + axisHeight,
              width: gutter,
              child: Stack(
                children: [
                  for (final tick in axis.ticks.skip(1))
                    Positioned(
                      left: 0,
                      right: 4,
                      top:
                          inset +
                          plotHeight * (1 - tick / axis.maximum) -
                          inset,
                      child: OverviewYAxisLabel(tickLabel(tick)),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Builder(
                builder: (context) {
                  final plot = SizedBox(
                    width: plotWidth,
                    child: Column(
                      children: [
                        SizedBox(height: inset),
                        SizedBox(
                          height: plotHeight,
                          child: CustomPaint(
                            painter: _BarsPainter(
                              groups: groups,
                              firstColor: firstColor,
                              secondColor: secondColor,
                              thirdValues: thirdValues,
                              thirdColor: thirdColor,
                              stacked: stacked,
                              singleSeries: singleSeries,
                              goals: goals,
                              scale: axis,
                              selected: selected,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final (index, group) in groups.indexed)
                                  Expanded(
                                    child: Semantics(
                                      key: ValueKey(group.label),
                                      label: group.label,
                                      button: true,
                                      selected: index == selected,
                                      child: InkWell(
                                        onTap: () => onSelect(index),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(
                          height: axisHeight,
                          width: plotWidth,
                          child: monthNumbers
                              ? const YearAxisLabels()
                              : Stack(
                                  children: [
                                    for (final (index, group) in groups.indexed)
                                      if (group.tick case final String label)
                                        Positioned(
                                          left:
                                              ((index + .5) * groupWidth -
                                                      tickWidth / 2)
                                                  .clamp(
                                                    0.0,
                                                    math.max(
                                                      0.0,
                                                      plotWidth - tickWidth,
                                                    ),
                                                  ),
                                          width: tickWidth,
                                          top: 2,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              label,
                                              style: OverviewStyles.chartLabel,
                                            ),
                                          ),
                                        ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  );
                  return fitGroups
                      ? plot
                      : SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: plot,
                        );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BarsPainter extends CustomPainter {
  const _BarsPainter({
    required this.groups,
    required this.firstColor,
    required this.secondColor,
    required this.thirdValues,
    required this.thirdColor,
    required this.stacked,
    required this.singleSeries,
    required this.goals,
    required this.scale,
    required this.selected,
  });

  final List<BarPair> groups;
  final Color firstColor;
  final Color secondColor;
  final List<double?>? thirdValues;
  final Color? thirdColor;
  final bool stacked;
  final bool singleSeries;
  final List<ChartGoalLine> goals;
  final BarChartScale scale;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    double y(double value) => (size.height - 1) * (1 - value / scale.maximum);
    final slot = size.width / groups.length;
    if (selected case final int index) {
      canvas.drawRect(
        Rect.fromLTWH(index * slot, 0, slot, size.height),
        Paint()..color = AppColors.green.withValues(alpha: .10),
      );
    }
    final grid = Paint()..color = OverviewStyles.chartGrid;
    for (final tick in scale.ticks) {
      canvas.drawLine(Offset(0, y(tick)), Offset(size.width, y(tick)), grid);
    }
    final third = thirdValues;
    final barWidth = math.min(12.0, slot * (third == null ? .34 : .24));
    final halfGap = math.min(1.0, slot * (third == null ? .09 : .04));
    void drawBar(double x, double? value, Color color) {
      if (value == null) return;
      final top = math.min(y(value), size.height - 2);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(x, top, x + barWidth, size.height),
          topLeft: const Radius.circular(2),
          topRight: const Radius.circular(2),
        ),
        Paint()..color = color,
      );
    }

    for (final (index, group) in groups.indexed) {
      final center = (index + .5) * slot;
      if (stacked) {
        if (group.first == null && group.second == null) continue;
        final water = group.first ?? 0;
        final total = water + (group.second ?? 0);
        final width = math.min(18.0, slot * .64);
        final left = center - width / 2;
        final top = math.min(y(total), size.height - 2);
        final split = water == 0
            ? size.height
            : water == total
            ? top
            : y(water).clamp(top, size.height);
        final rect = Rect.fromLTRB(left, top, left + width, size.height);
        canvas.save();
        canvas.clipRRect(
          RRect.fromRectAndCorners(
            rect,
            topLeft: const Radius.circular(2),
            topRight: const Radius.circular(2),
          ),
        );
        if (total == 0) {
          canvas.drawRect(rect, Paint()..color = firstColor);
        } else {
          canvas.drawRect(
            Rect.fromLTRB(left, top, left + width, split),
            Paint()..color = secondColor,
          );
          if (water > 0) {
            canvas.drawRect(
              Rect.fromLTRB(left, split, left + width, size.height),
              Paint()..color = firstColor,
            );
          }
        }
        canvas.restore();
      } else if (singleSeries) {
        drawBar(center - barWidth / 2, group.first, firstColor);
      } else if (third == null) {
        drawBar(center - halfGap - barWidth, group.first, firstColor);
        drawBar(center + halfGap, group.second, secondColor);
      } else {
        drawBar(center - 1.5 * barWidth - 2 * halfGap, group.first, firstColor);
        drawBar(center - barWidth / 2, group.second, secondColor);
        drawBar(center + barWidth / 2 + 2 * halfGap, third[index], thirdColor!);
      }
    }
    for (final goal in goals) {
      goal.paint(canvas, size.width, y(goal.value));
    }
  }

  @override
  bool shouldRepaint(_BarsPainter oldDelegate) => true;
}
