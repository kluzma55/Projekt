import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../models/in_memory/weight_history.dart';
import 'app_colors.dart';
import 'app_tokens.dart';
import 'diary_date_header.dart';
import 'overview_stat_widgets.dart';
import 'year_axis_labels.dart';

String weightNumber(double value) =>
    value.toString().replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ',');

String measurementDateLabel(DateTime date) =>
    '${date.day}. ${date.month}. ${date.year}';

String _pointLabel(WeightChartPoint point, {required bool monthlyAverage}) {
  if (monthlyAverage) {
    final weight = double.parse(point.weightKg.toStringAsFixed(2));
    return '${DiaryDateUtils.formatMonthYear(point.date)} · Průměr ${weightNumber(weight)} kg';
  }
  return '${measurementDateLabel(point.date)} · ${weightNumber(point.weightKg)} kg';
}

class WeightChart extends StatefulWidget {
  const WeightChart({super.key, required this.series});

  final WeightSeries series;

  @override
  State<WeightChart> createState() => _WeightChartState();
}

class _WeightChartState extends State<WeightChart> {
  int? _selected;

  void _togglePoint(int? index) {
    setState(() => _selected = _selected == index ? null : index);
  }

  @override
  void didUpdateWidget(WeightChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.series;
    final after = widget.series;
    final selected = _selected;
    if (selected == null) return;
    if (before.start != after.start ||
        before.period != after.period ||
        before.chartPoints.elementAtOrNull(selected) !=
            after.chartPoints.elementAtOrNull(selected)) {
      _selected = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final series = widget.series;
    final chartPoints = series.chartPoints;
    final values = chartPoints.map((point) => point.weightKg);
    final lowest = values.reduce(math.min);
    final highest = values.reduce(math.max);
    final padding = math.max(.1, (highest - lowest) * .1);
    final top = highest + padding;
    final bottom = lowest - padding;
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final isYear = series.period == WeightPeriod.year;
    final tickWidth = 24 * scale;
    final plotHeight = math.max(94.0, 60 * scale);
    final ticks = series.ticks;
    // Let long axes scroll at larger font sizes while retaining every label.
    final minTickGap = [
      for (var index = 1; index < ticks.length; index++)
        series.positionOf(ticks[index]) - series.positionOf(ticks[index - 1]),
    ].reduce(math.min);
    final minPlotWidth = tickWidth / minTickGap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final gutter = isYear
                ? math.min(48 * scale, constraints.maxWidth / 3)
                : 48 * scale;
            final width = isYear
                ? constraints.maxWidth
                : math.max(
                    constraints.maxWidth,
                    minPlotWidth + gutter + tickWidth,
                  );
            final trailing = isYear ? AppSpacing.smallGap : tickWidth;
            final plotWidth = width - gutter - trailing;
            final points = [
              for (final point in chartPoints)
                Offset(
                  gutter + series.chartPositionOf(point.date) * plotWidth,
                  6 +
                      (top - point.weightKg) /
                          (top - bottom) *
                          (plotHeight - 12),
                ),
            ];
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: width,
                height: plotHeight + 20 * scale,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (details) {
                          int? closest;
                          var distance = 24.0;
                          for (final (index, point) in points.indexed) {
                            final candidate =
                                (point - details.localPosition).distance;
                            if (candidate < distance) {
                              distance = candidate;
                              closest = index;
                            }
                          }
                          _togglePoint(closest);
                        },
                        child: CustomPaint(
                          painter: _WeightPlot(
                            points: points,
                            labels: [
                              for (final point in chartPoints)
                                _pointLabel(point, monthlyAverage: isYear),
                            ],
                            select: _togglePoint,
                            selected: _selected,
                            plot: Rect.fromLTWH(
                              gutter,
                              6,
                              plotWidth,
                              plotHeight - 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                    for (final (index, value) in [
                      top,
                      (top + bottom) / 2,
                      bottom,
                    ].indexed)
                      Positioned(
                        left: 0,
                        top: (plotHeight - 12) * index / 2,
                        width: gutter - AppSpacing.smallGap,
                        child: IgnorePointer(
                          child: OverviewYAxisLabel(
                            weightNumber(
                              double.parse(value.toStringAsFixed(1)),
                            ),
                          ),
                        ),
                      ),
                    if (isYear)
                      Positioned(
                        left: gutter,
                        right: trailing,
                        top: plotHeight + 2,
                        bottom: 0,
                        child: const IgnorePointer(child: YearAxisLabels()),
                      )
                    else
                      for (final tick in ticks)
                        Positioned(
                          left:
                              gutter +
                              series.positionOf(tick) * plotWidth -
                              tickWidth / 2,
                          top: plotHeight + 2,
                          width: tickWidth,
                          child: IgnorePointer(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${tick.day}.',
                                style: OverviewStyles.chartLabel,
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            );
          },
        ),
        if (_selected case final int index)
          Semantics(
            liveRegion: true,
            child: Text(
              _pointLabel(chartPoints[index], monthlyAverage: isYear),
              textAlign: TextAlign.center,
              style: AppTextStyles.fieldLabel,
            ),
          ),
      ],
    );
  }
}

class _WeightPlot extends CustomPainter {
  const _WeightPlot({
    required this.points,
    required this.labels,
    required this.select,
    required this.selected,
    required this.plot,
  });

  final List<Offset> points;
  final List<String> labels;
  final ValueChanged<int> select;
  final int? selected;
  final Rect plot;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = OverviewStyles.chartGrid;
    for (final y in [plot.top, plot.center.dy, plot.bottom]) {
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
    }
    final line = Paint()
      ..color = AppColors.green
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var index = 1; index < points.length; index++) {
      canvas.drawLine(points[index - 1], points[index], line);
    }
    for (final (index, point) in points.indexed) {
      canvas.drawCircle(point, index == selected ? 5 : 3, line);
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (final (index, point) in points.indexed)
          CustomPainterSemantics(
            rect: Rect.fromCircle(
              center: point,
              radius: 12,
            ).intersect(Offset.zero & size),
            properties: SemanticsProperties(
              label: labels[index],
              textDirection: TextDirection.ltr,
              button: true,
              onTap: () => select(index),
            ),
          ),
      ];

  @override
  bool shouldRepaint(_WeightPlot oldDelegate) => true;
}
