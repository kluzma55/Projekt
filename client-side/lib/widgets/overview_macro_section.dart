import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/in_memory/macro_statistics.dart';
import '../models/in_memory/weight_history.dart' show WeightPeriod;
import '../services/diary_food_sync_service.dart';
import 'app_colors.dart';
import 'app_tokens.dart';
import 'diary_date_header.dart';
import 'overview_detail_widgets.dart';
import 'overview_period_labels.dart';
import 'overview_stat_widgets.dart';
import 'paired_bar_chart.dart';
import 'primitives/app_card.dart';
import 'primitives/app_equal_row.dart';

const _macros = {
  Macro.protein: (
    label: 'Bílkoviny',
    color: AppColors.macroProtein,
    stripe: AppColors.macroProteinOver,
  ),
  Macro.carbs: (
    label: 'Sacharidy',
    color: AppColors.macroCarbs,
    stripe: AppColors.macroCarbsOver,
  ),
  Macro.fat: (
    label: 'Tuky',
    color: AppColors.macroFat,
    stripe: AppColors.macroFatOver,
  ),
};

class OverviewMacroSection extends StatelessWidget {
  const OverviewMacroSection({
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
        Icons.restaurant_outlined,
        size: 22,
        color: AppColors.green,
      ),
      title: const Text('Makroživiny', style: OverviewStyles.sectionHeading),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.fromLTRB(
        AppSpacing.itemGap,
        0,
        AppSpacing.itemGap,
        AppSpacing.itemGap,
      ),
      children: [
        _MacroContent(
          key: ValueKey((database, period, start, end, today)),
          section: this,
        ),
      ],
    ),
  );
}

class _MacroContent extends StatefulWidget {
  const _MacroContent({super.key, required this.section});

  final OverviewMacroSection section;

  @override
  State<_MacroContent> createState() => _MacroContentState();
}

class _MacroContentState extends State<_MacroContent>
    with OverviewBucketSelection<_MacroContent> {
  late Future<MacroStatistics> _statistics = _load();

  Future<MacroStatistics> _load() async {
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
    final data = await section.database.getMacroHistory(
      DiaryDateUtils.formatDateKey(section.start),
      DiaryDateUtils.formatDateKey(cutoff),
    );
    return MacroStatistics(
      start: section.start,
      end: section.end,
      today: section.today,
      recorded: data.days,
      profile: data.profile,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<MacroStatistics>(
    future: _statistics,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Column(
          children: [
            const Text(
              'Makroživiny se nepodařilo načíst.',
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
      if (snapshot.data case final MacroStatistics stats) {
        return _buildStatistics(stats);
      }
      return const LinearProgressIndicator();
    },
  );

  Widget _buildStatistics(MacroStatistics stats) {
    final period = widget.section.period;
    final buckets = stats.buckets(period);
    final selection = selectedBucket;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.itemGap,
          runSpacing: 4,
          children: [
            for (final item in _macros.values)
              OverviewLegendItem(
                label: item.label,
                swatch: OverviewLegendDot(item.color),
              ),
          ],
        ),
        PairedBarChart(
          groups: [
            for (final (index, bucket) in buckets.indexed)
              (
                first: bucket.averages[Macro.protein],
                second: bucket.averages[Macro.carbs],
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
          thirdValues: [
            for (final bucket in buckets) bucket.averages[Macro.fat],
          ],
          firstColor: AppColors.macroProtein,
          secondColor: AppColors.macroCarbs,
          thirdColor: AppColors.macroFat,
          goals: const [],
          tickLabel: formatOverviewNumber,
          selected: selection,
          monthNumbers: period == WeightPeriod.year,
          minimumGroupWidth: 0,
          minimumTickStep: 1,
          onSelect: (index) {
            if (period == WeightPeriod.month) {
              showDialog<void>(
                context: context,
                builder: (_) => _MacroMonthDialog(bucket: buckets[index]),
              );
            } else {
              toggleBucket(index);
            }
          },
        ),
        if (!stats.summary.hasData)
          const Text(
            'V tomto období nejsou dostupné údaje o makroživinách.',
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
                  ..._goalValues(buckets[selection], stats.goals),
              ],
            ),
          ),
        const SizedBox(height: 4),
        const Text('Denní průměry', style: AppTextStyles.fieldLabel),
        ..._goalValues(stats.summary, stats.goals, summary: true),
      ],
    );
  }
}

String _bucketLabel(MacroSummary bucket, WeightPeriod period) =>
    switch (period) {
      WeightPeriod.week => overviewDayLabel(bucket.start),
      WeightPeriod.month => overviewLongRange(bucket.start, bucket.end),
      WeightPeriod.year => DiaryDateUtils.formatMonthYear(bucket.start),
    };

Iterable<Widget> _goalValues(
  MacroSummary bucket,
  MacroGrams goals, {
  bool summary = false,
}) sync* {
  for (final (index, entry) in _macros.entries.indexed) {
    if (index > 0) yield const SizedBox(height: 4);
    final metadata = entry.value;
    yield OverviewGoalValue(
      label: metadata.label,
      value: bucket.averages[entry.key],
      goal: goals.forMacro(entry.key),
      unit: 'g',
      detailDecimals: 0,
      color: summary ? metadata.color : null,
      stripeColor: summary ? metadata.stripe : null,
    );
  }
}

class _MacroMonthDialog extends StatelessWidget {
  const _MacroMonthDialog({required this.bucket});

  final MacroSummary bucket;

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
              for (final entry in _macros.entries)
                OverviewAverageCard(
                  label: entry.value.label,
                  value: bucket.averages[entry.key],
                  unit: 'g',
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
          headings: [for (final metadata in _macros.values) metadata.label],
          days: [
            for (final day in bucket.days)
              (
                date: day.date,
                future: day.future,
                values: [for (final macro in Macro.values) day.value(macro)],
              ),
          ],
        ),
      ],
    ),
  );
}
