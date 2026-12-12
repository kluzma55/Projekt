import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/in_memory/hydration_statistics.dart';
import '../models/in_memory/weight_history.dart' show WeightPeriod;
import '../services/diary_food_sync_service.dart';
import 'app_colors.dart';
import 'app_tokens.dart';
import 'chart_goal_line.dart';
import 'diary_date_header.dart';
import 'overview_detail_widgets.dart';
import 'overview_period_labels.dart';
import 'overview_stat_widgets.dart';
import 'paired_bar_chart.dart';
import 'primitives/app_card.dart';
import 'primitives/app_equal_row.dart';

class OverviewHydrationSection extends StatelessWidget {
  const OverviewHydrationSection({
    super.key,
    required this.database,
    required this.period,
    required this.start,
    required this.end,
    required this.today,
  });

  final UserDatabase database;
  final WeightPeriod period;
  final DateTime start;
  final DateTime end;
  final DateTime today;

  @override
  Widget build(BuildContext context) => AppCard(
    backgroundColor: AppColors.lightGreen,
    padding: EdgeInsets.zero,
    child: ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      iconColor: AppColors.green,
      collapsedIconColor: AppColors.green,
      leading: const Icon(
        CupertinoIcons.drop,
        size: 22,
        color: AppColors.green,
      ),
      title: const Text('Pitný režim', style: OverviewStyles.sectionHeading),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.fromLTRB(
        AppSpacing.itemGap,
        0,
        AppSpacing.itemGap,
        AppSpacing.itemGap,
      ),
      children: [
        _HydrationContent(
          key: ValueKey((database, period, start, end, today)),
          section: this,
        ),
      ],
    ),
  );
}

class _HydrationContent extends StatefulWidget {
  const _HydrationContent({super.key, required this.section});

  final OverviewHydrationSection section;

  @override
  State<_HydrationContent> createState() => _HydrationContentState();
}

class _HydrationContentState extends State<_HydrationContent>
    with OverviewBucketSelection<_HydrationContent> {
  late Future<HydrationStatistics> _statistics = _load();

  Future<HydrationStatistics> _load() async {
    final section = widget.section;
    try {
      await DiaryFoodSyncService.syncRecentDays(
        userDb: section.database,
        today: section.today,
      );
    } catch (_) {}
    final cutoff = section.end.isAfter(section.today)
        ? section.today
        : section.end;
    final data = await section.database.getHydrationHistory(
      DiaryDateUtils.formatDateKey(section.start),
      DiaryDateUtils.formatDateKey(cutoff),
    );
    return HydrationStatistics(
      start: section.start,
      end: section.end,
      today: section.today,
      recorded: data.days,
      goalMl: data.goalMl,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<HydrationStatistics>(
    future: _statistics,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Column(
          children: [
            const Text(
              'Pitný režim se nepodařilo načíst.',
              style: AppTextStyles.bodyMuted,
            ),
            TextButton(
              onPressed: () {
                final next = _load();
                setState(() {
                  _statistics = next;
                });
              },
              child: const Text('Zkusit znovu'),
            ),
          ],
        );
      }
      if (snapshot.data case final HydrationStatistics stats) {
        return _buildStatistics(stats);
      }
      return const LinearProgressIndicator();
    },
  );

  Widget _buildStatistics(HydrationStatistics stats) {
    final period = widget.section.period;
    final buckets = stats.buckets(period);
    final selection = selectedBucket;
    final goal = stats.goalMl;
    final goalLine = goal == null
        ? null
        : ChartGoalLine(
            value: goal,
            label: 'Cíl',
            color: AppColors.waterGoalBlue,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.itemGap,
          runSpacing: 4,
          children: [
            const OverviewLegendItem(
              label: 'Voda',
              swatch: OverviewLegendDot(AppColors.waterBlue),
            ),
            const OverviewLegendItem(
              label: 'Ostatní',
              swatch: OverviewLegendDot(AppColors.lightBlue),
            ),
            if (goalLine != null)
              OverviewLegendItem(
                label: goalLine.label,
                swatch: ChartGoalSwatch(line: goalLine),
              ),
          ],
        ),
        PairedBarChart(
          groups: [
            for (final (index, bucket) in buckets.indexed)
              (
                first: bucket.waterMl,
                second: bucket.otherMl,
                tick: switch (period) {
                  WeightPeriod.week => DiaryDateUtils.shortWeekdays[index],
                  WeightPeriod.month => overviewShortRange(
                    bucket.start,
                    bucket.end,
                  ),
                  WeightPeriod.year => null,
                },
                label: _bucketLabel(bucket, period),
              ),
          ],
          stacked: true,
          denseYAxis: true,
          firstColor: AppColors.waterBlue,
          secondColor: AppColors.lightBlue,
          goals: [?goalLine],
          tickLabel: formatOverviewNumber,
          selected: selection,
          monthNumbers: period == WeightPeriod.year,
          minimumGroupWidth: 0,
          onSelect: (index) {
            if (period == WeightPeriod.month) {
              showDialog<void>(
                context: context,
                builder: (_) => _HydrationMonthDialog(bucket: buckets[index]),
              );
            } else {
              toggleBucket(index);
            }
          },
        ),
        if (stats.summary.totalMl == null)
          const Text(
            'V tomto období nejsou dostupné údaje o pitném režimu.',
            style: AppTextStyles.bodyMuted,
          ),
        if (selection != null)
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.smallGap),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _bucketLabel(buckets[selection], period),
                  style: AppTextStyles.fieldLabel,
                ),
                if (buckets[selection].future)
                  const Text('Budoucí období', style: AppTextStyles.bodyMuted)
                else
                  ..._hydrationValues(buckets[selection], goal),
              ],
            ),
          ),
        const SizedBox(height: 4),
        const Text('Denní průměry', style: AppTextStyles.fieldLabel),
        ..._hydrationValues(stats.summary, goal, summary: true),
      ],
    );
  }
}

String _bucketLabel(HydrationSummary bucket, WeightPeriod period) =>
    switch (period) {
      WeightPeriod.week => overviewDayLabel(bucket.start),
      WeightPeriod.month => overviewLongRange(bucket.start, bucket.end),
      WeightPeriod.year => DiaryDateUtils.formatMonthYear(bucket.start),
    };

Iterable<Widget> _hydrationValues(
  HydrationSummary data,
  double? goal, {
  bool summary = false,
}) sync* {
  final total = data.totalMl;
  yield OverviewGoalValue(
    label: 'Tekutiny',
    value: total,
    goal: goal,
    unit: 'ml',
    detailDecimals: 0,
    color: summary ? AppColors.waterBlue : null,
    stripeColor: summary ? AppColors.waterGoalBlue : null,
    secondaryColor: summary ? AppColors.lightBlue : null,
    primaryShare: total != null && total > 0 ? data.waterMl! / total : 0,
  );
  if (summary) {
    yield const SizedBox(height: 4);
    yield const Divider(height: 1, color: AppColors.border);
  }
  for (final (label, amount, color) in [
    ('Voda', data.waterMl, AppColors.waterBlue),
    ('Ostatní', data.otherMl, AppColors.lightBlue),
  ]) {
    yield OverviewStatColumns(
      label: OverviewLegendItem(label: label, swatch: OverviewLegendDot(color)),
      value: amount == null ? '—' : '${formatOverviewNumber(amount)} ml',
      style: summary ? AppTextStyles.fieldLabel : AppTextStyles.bodyMuted,
    );
  }
}

class _HydrationMonthDialog extends StatelessWidget {
  const _HydrationMonthDialog({required this.bucket});

  final HydrationSummary bucket;

  @override
  Widget build(BuildContext context) => OverviewDetailDialog(
    title: overviewLongRange(bucket.start, bucket.end),
    onClose: () => Navigator.pop(context),
    maxWidth: 440,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Denní průměry', style: AppTextStyles.fieldLabel),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
            final cards = [
              OverviewAverageCard(
                label: 'Voda',
                value: bucket.waterMl,
                unit: 'ml',
              ),
              OverviewAverageCard(
                label: 'Ostatní',
                value: bucket.otherMl,
                unit: 'ml',
              ),
              OverviewAverageCard(
                label: 'Celkem',
                value: bucket.totalMl,
                unit: 'ml',
              ),
            ];
            return constraints.maxWidth >= 248 * scale
                ? AppEqualRow(
                    gap: AppSpacing.smallGap,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: cards,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.smallGap,
                    children: cards,
                  );
          },
        ),
        const SizedBox(height: AppSpacing.smallGap),
        OverviewDailyTable(
          headings: const ['Voda', 'Ostatní', 'Celkem'],
          days: [
            for (final day in bucket.days)
              (
                date: day.date,
                future: day.future,
                values: [
                  day.amounts?.pureWaterMl,
                  day.amounts?.otherDrinksMl,
                  if (day.amounts case final HydrationAmounts amounts)
                    amounts.pureWaterMl + amounts.otherDrinksMl
                  else
                    null,
                ],
              ),
          ],
        ),
      ],
    ),
  );
}
