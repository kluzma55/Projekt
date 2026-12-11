import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/in_memory/activity_statistics.dart';
import '../models/in_memory/weight_history.dart' show WeightPeriod;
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

class OverviewActivitySection extends StatelessWidget {
  const OverviewActivitySection({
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
        Icons.directions_walk_outlined,
        size: 22,
        color: AppColors.green,
      ),
      title: const Text('Aktivity', style: OverviewStyles.sectionHeading),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.fromLTRB(
        AppSpacing.itemGap,
        0,
        AppSpacing.itemGap,
        AppSpacing.itemGap,
      ),
      children: [
        _ActivityContent(
          key: ValueKey((database, period, start, end, today)),
          section: this,
        ),
      ],
    ),
  );
}

class _ActivityContent extends StatefulWidget {
  const _ActivityContent({super.key, required this.section});

  final OverviewActivitySection section;

  @override
  State<_ActivityContent> createState() => _ActivityContentState();
}

class _ActivityContentState extends State<_ActivityContent>
    with OverviewBucketSelection<_ActivityContent> {
  late Future<ActivityStatistics> _statistics = _load();

  Future<ActivityStatistics> _load() async {
    final section = widget.section;
    final cutoff = section.end.isAfter(section.today)
        ? section.today
        : section.end;
    final history = await section.database.getActivityHistory(
      DiaryDateUtils.formatDateKey(section.start),
      DiaryDateUtils.formatDateKey(cutoff),
    );
    return ActivityStatistics(
      start: section.start,
      end: section.end,
      today: section.today,
      recorded: history.days,
      profile: history.profile,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ActivityStatistics>(
    future: _statistics,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Column(
          children: [
            const Text(
              'Aktivity se nepodařilo načíst.',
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
      if (snapshot.data case final ActivityStatistics stats) {
        return _buildStatistics(stats);
      }
      return const LinearProgressIndicator();
    },
  );

  Widget _buildStatistics(ActivityStatistics stats) {
    final period = widget.section.period;
    final buckets = stats.buckets(period);
    final goal = stats.goal;
    final goalLine = goal == null
        ? null
        : ChartGoalLine(value: goal, label: 'Cíl', color: AppColors.darkGreen);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.itemGap,
          runSpacing: 4,
          children: [
            const OverviewLegendItem(
              label: 'Aktivní výdej',
              swatch: OverviewLegendDot(AppColors.green),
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
                first: bucket.averageKcal,
                second: null,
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
          singleSeries: true,
          firstColor: AppColors.green,
          secondColor: AppColors.green,
          goals: [?goalLine],
          tickLabel: formatOverviewNumber,
          selected: selectedBucket,
          monthNumbers: period == WeightPeriod.year,
          minimumGroupWidth: 0,
          onSelect: (index) {
            if (period == WeightPeriod.month) {
              showDialog<void>(
                context: context,
                builder: (_) => _ActivityMonthDialog(bucket: buckets[index]),
              );
            } else {
              toggleBucket(index);
            }
          },
        ),
        if (stats.summary.activityCount == 0)
          const Text(
            'V tomto období nejsou zaznamenané žádné aktivity.',
            style: AppTextStyles.bodyMuted,
          ),
        if (selectedBucket case final int index)
          _ActivityBucketDetail(
            bucket: buckets[index],
            period: period,
            goal: goal,
          ),
        const SizedBox(height: 4),
        const Text('Denní průměr', style: AppTextStyles.fieldLabel),
        OverviewGoalValue(
          label: 'Aktivní výdej',
          value: stats.summary.averageKcal,
          goal: goal,
          color: AppColors.green,
          stripeColor: AppColors.darkGreen,
          showMissingGoal: false,
          summaryLabel: Row(
            children: [
              const Flexible(
                child: Text('Aktivní výdej', style: AppTextStyles.fieldLabel),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Jak se počítá cíl aktivního výdeje',
                onPressed: () => _showGoalInfo(context, stats),
                constraints: const BoxConstraints.tightFor(
                  width: 32,
                  height: 24,
                ),
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
                icon: const Icon(
                  Icons.info_outline,
                  size: 18,
                  color: AppColors.green,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        const Divider(height: 1, color: AppColors.border),
        const Text('Celkem za období', style: AppTextStyles.fieldLabel),
        ..._totals(stats.summary),
      ],
    );
  }
}

Future<void> _showGoalInfo(BuildContext context, ActivityStatistics stats) =>
    showDialog<void>(
      context: context,
      builder: (context) => OverviewDetailDialog(
        title: 'Cíl aktivního výdeje',
        onClose: () => Navigator.pop(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.smallGap,
          children: [
            const Text(
              'Cíl aktivního výdeje je rozdíl mezi celkovým denním cílem a energií, kterou tělo spotřebuje v klidu.',
            ),
            if (stats.goal case final double goal) ...[
              _totalRow('Denní cíl', _energy(stats.dailyExpenditureGoal)),
              _totalRow('Bazální metabolismus', '−${_energy(stats.basalKcal)}'),
              const Divider(height: 1, color: AppColors.border),
              _totalRow('Cíl aktivního výdeje', _energy(goal), bold: true),
            ] else
              const Text(
                'V Profilu chybí údaje pro výpočet nebo denní cíl nepřevyšuje bazální metabolismus.',
                style: AppTextStyles.bodyMuted,
              ),
            const Text(
              'Denní průměr zahrnuje pouze dny se zaznamenanou aktivitou.',
              style: AppTextStyles.bodyMuted,
            ),
          ],
        ),
      ),
    );

String _bucketLabel(ActivitySummary bucket, WeightPeriod period) =>
    switch (period) {
      WeightPeriod.week => overviewDayLabel(bucket.start),
      WeightPeriod.month => overviewLongRange(bucket.start, bucket.end),
      WeightPeriod.year => DiaryDateUtils.formatMonthYear(bucket.start),
    };

String formatActivityMinutes(int minutes) {
  final hours = minutes ~/ 60;
  final remainder = minutes % 60;
  if (hours == 0) return '$remainder min';
  return remainder == 0 ? '$hours h' : '$hours h $remainder min';
}

String _duration(ActivitySummary summary) {
  final minutes = summary.totalMinutes;
  final formatted = minutes == null ? '—' : formatActivityMinutes(minutes);
  return summary.durationIncomplete ? '$formatted (neúplná)' : formatted;
}

String _energy(double? kcal) =>
    kcal == null ? '—' : '${formatOverviewNumber(kcal)} kcal';

Widget _totalRow(String label, String value, {bool bold = false}) {
  final style = bold
      ? AppTextStyles.fieldLabel.copyWith(fontWeight: FontWeight.w700)
      : AppTextStyles.fieldLabel;
  return OverviewStatColumns(
    label: Text(label, style: style),
    value: value,
    style: style,
  );
}

Iterable<Widget> _totals(ActivitySummary summary, {bool showEnergy = true}) => [
  _totalRow(
    'Počet aktivit',
    formatOverviewNumber(summary.activityCount.toDouble()),
  ),
  _totalRow('Celková doba', _duration(summary)),
  if (showEnergy) _totalRow('Aktivní energie', _energy(summary.totalKcal)),
];

class _ActivityBucketDetail extends StatelessWidget {
  const _ActivityBucketDetail({
    required this.bucket,
    required this.period,
    required this.goal,
  });

  final ActivitySummary bucket;
  final WeightPeriod period;
  final double? goal;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpacing.smallGap),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_bucketLabel(bucket, period), style: AppTextStyles.fieldLabel),
        if (bucket.future)
          const Text('Budoucí období', style: AppTextStyles.bodyMuted)
        else if (bucket.activityCount == 0)
          const Text('Bez záznamu', style: AppTextStyles.bodyMuted)
        else ...[
          OverviewGoalValue(
            label: period == WeightPeriod.year
                ? 'Denní průměr'
                : 'Aktivní výdej',
            value: bucket.averageKcal,
            goal: goal,
            detailDecimals: 0,
            showMissingGoal: false,
          ),
          if (period == WeightPeriod.year)
            const Text('Celkem za měsíc', style: AppTextStyles.fieldLabel),
          ..._totals(bucket, showEnergy: period == WeightPeriod.year),
        ],
      ],
    ),
  );
}

class _ActivityMonthDialog extends StatelessWidget {
  const _ActivityMonthDialog({required this.bucket});

  final ActivitySummary bucket;

  @override
  Widget build(BuildContext context) => OverviewDetailDialog(
    title: overviewLongRange(bucket.start, bucket.end),
    onClose: () => Navigator.pop(context),
    maxWidth: 440,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.smallGap,
      children: [
        const Text('Celkem za období', style: AppTextStyles.fieldLabel),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
            final cards = [
              OverviewAverageCard(
                label: 'Aktivity',
                value: bucket.activityCount.toDouble(),
                unit: '',
                formattedValue: formatOverviewNumber(
                  bucket.activityCount.toDouble(),
                ),
              ),
              OverviewAverageCard(
                label: 'Doba',
                value: null,
                unit: '',
                formattedValue: _duration(bucket),
              ),
              OverviewAverageCard(
                label: 'Energie',
                value: bucket.totalKcal,
                unit: 'kcal',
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
        OverviewDailyTable(
          headings: const ['Aktivity', 'Doba', 'Výdej'],
          days: [
            for (final day in bucket.days)
              (
                date: day.date,
                future: day.future,
                values: [
                  day.totals?.count.toDouble(),
                  day.totals?.minutes?.toDouble(),
                  day.totals?.kcal,
                ],
              ),
          ],
          formatValue: (column, value) => column == 1 && value != 0
              ? formatActivityMinutes(value.toInt())
              : formatOverviewNumber(value),
        ),
        _totalRow('Denní průměr výdeje', _energy(bucket.averageKcal)),
      ],
    ),
  );
}
