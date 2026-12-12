import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/in_memory/energy_statistics.dart';
import '../models/in_memory/weight_history.dart' show WeightPeriod;
import '../services/diary_food_sync_service.dart';
import 'app_colors.dart';
import 'app_tokens.dart';
import 'diary_date_header.dart';
import 'overview_stat_widgets.dart';
import 'overview_detail_widgets.dart';
import 'overview_period_labels.dart';
import 'paired_bar_chart.dart';
import 'primitives/app_card.dart';
import 'primitives/app_equal_row.dart';

const _intakeColor = AppColors.green;
const _expenditureColor = AppColors.energyExpenditureGreen;

class OverviewEnergySection extends StatelessWidget {
  const OverviewEnergySection({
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
        CupertinoIcons.flame,
        size: 22,
        color: AppColors.green,
      ),
      title: const Text(
        'Kalorický příjem a výdej',
        style: OverviewStyles.sectionHeading,
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.fromLTRB(
        AppSpacing.itemGap,
        0,
        AppSpacing.itemGap,
        AppSpacing.itemGap,
      ),
      children: [
        _EnergyContent(
          key: ValueKey((database, period, start, end, today)),
          section: this,
        ),
      ],
    ),
  );
}

class _EnergyContent extends StatefulWidget {
  const _EnergyContent({super.key, required this.section});

  final OverviewEnergySection section;

  @override
  State<_EnergyContent> createState() => _EnergyContentState();
}

class _EnergyContentState extends State<_EnergyContent>
    with OverviewBucketSelection<_EnergyContent> {
  late Future<EnergyStatistics> _statistics = _load();

  Future<EnergyStatistics> _load() async {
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
    final result = await section.database.getEnergyHistory(
      DiaryDateUtils.formatDateKey(section.start),
      DiaryDateUtils.formatDateKey(cutoff),
    );
    return EnergyStatistics(
      start: section.start,
      end: section.end,
      today: section.today,
      intake: result.intake,
      activity: result.activity,
      profile: result.profile,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<EnergyStatistics>(
    future: _statistics,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Column(
          children: [
            const Text(
              'Kalorické údaje se nepodařilo načíst.',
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
      if (snapshot.data case final EnergyStatistics stats) {
        return _buildStatistics(stats);
      }
      return const LinearProgressIndicator();
    },
  );

  Widget _buildStatistics(EnergyStatistics stats) {
    final period = widget.section.period;
    final yearly = period == WeightPeriod.year;
    final monthly = period == WeightPeriod.month;
    final buckets = switch (period) {
      WeightPeriod.week => stats.dailyBuckets,
      WeightPeriod.month => stats.sevenDayBuckets,
      WeightPeriod.year => stats.monthlyBuckets,
    };
    final summary = stats.summary;
    final groups = [
      for (final (index, bucket) in buckets.indexed)
        (
          first: bucket.summary.intake.value,
          second: bucket.summary.expenditure.value,
          tick: switch (period) {
            WeightPeriod.week => DiaryDateUtils.shortWeekdays[index],
            WeightPeriod.month => _sectionDaysLabel(bucket),
            _ => null,
          },
          label: monthly
              ? _sectionDateLabel(bucket)
              : _bucketLabel(bucket, yearly),
        ),
    ];
    final selection = selectedBucket;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.itemGap,
          runSpacing: 4,
          children: [
            OverviewLegendItem(
              label: 'Příjem',
              swatch: OverviewLegendDot(_intakeColor),
            ),
            OverviewLegendItem(
              label: 'Výdej',
              swatch: OverviewLegendDot(_expenditureColor),
            ),
          ],
        ),
        PairedBarChart(
          groups: groups,
          firstColor: _intakeColor,
          secondColor: _expenditureColor,
          goals: const [],
          tickLabel: (value) => formatOverviewNumber(value),
          selected: selection,
          onSelect: (index) {
            if (monthly) {
              showDialog<void>(
                context: context,
                builder: (_) => _EnergySectionDialog(bucket: buckets[index]),
              );
            } else {
              toggleBucket(index);
            }
          },
          monthNumbers: yearly,
          minimumGroupWidth: monthly
              ? 0
              : yearly
              ? 14
              : 26,
        ),
        if (!summary.hasData)
          const Text(
            'V tomto období nejsou dostupné kalorické údaje.',
            style: AppTextStyles.bodyMuted,
          ),
        if (selection != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.smallGap),
            child: _EnergyDetails(
              bucket: buckets[selection],
              stats: stats,
              yearly: yearly,
            ),
          ),
        const SizedBox(height: 4),
        const Text('Denní průměry', style: AppTextStyles.fieldLabel),
        OverviewGoalValue(
          label: 'Příjem',
          value: summary.intake.value,
          goal: stats.intakeGoal,
          color: _intakeColor,
          stripeColor: AppColors.darkGreen,
        ),
        const SizedBox(height: 4),
        OverviewGoalValue(
          label: 'Výdej',
          value: summary.expenditure.value,
          goal: stats.expenditureGoal,
          color: _expenditureColor,
          stripeColor: AppColors.green,
        ),
        const SizedBox(height: 4),
        const Divider(height: 1, color: AppColors.border),
        OverviewStatColumns(
          label: Row(
            children: [
              const Flexible(
                child: Text('Odhad bilance', style: AppTextStyles.fieldLabel),
              ),
              IconButton(
                tooltip: 'Jak se počítá bilance',
                onPressed: () => _showBalanceInfo(context, summary),
                constraints: const BoxConstraints.tightFor(
                  width: 44,
                  height: 44,
                ),
                icon: const Icon(
                  Icons.info_outline,
                  size: 18,
                  color: AppColors.green,
                ),
              ),
            ],
          ),
          value: _balanceLabel(summary.balance.value),
          style: AppTextStyles.fieldLabel,
          crossAxisAlignment: CrossAxisAlignment.center,
        ),
      ],
    );
  }
}

Future<void> _showBalanceInfo(
  BuildContext context,
  EnergySummary summary,
) => showDialog<void>(
  context: context,
  builder: (context) => OverviewDetailDialog(
    title: 'Energetická bilance',
    onClose: () => Navigator.pop(context),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Bilance ukazuje průměrný rozdíl mezi přijatou a vydanou energií za den.',
        ),
        const SizedBox(height: AppSpacing.smallGap),
        const Text(
          '− kcal: vydáváte více energie, než přijímáte.\n'
          '+ kcal: přijímáte více energie, než vydáváte.\n'
          '0 kcal: příjem a výdej jsou vyrovnané.',
        ),
        const SizedBox(height: AppSpacing.smallGap),
        const Text(
          'Výdej zahrnuje odhad bazálního metabolismu a zaznamenané aktivity. Bilance se počítá pouze ze dní s dostupným příjmem a výdejem.',
        ),
        const SizedBox(height: AppSpacing.smallGap),
        Text(
          'Dny s údaji: příjem ${summary.intake.days} • výdej ${summary.expenditure.days} • bilance ${summary.balance.days}',
        ),
        const SizedBox(height: AppSpacing.smallGap),
        const Text('Plnění se porovnává s aktuálními denními cíli z profilu.'),
      ],
    ),
  ),
);

String _bucketLabel(EnergyBucket bucket, bool yearly) => yearly
    ? DiaryDateUtils.formatMonthYear(bucket.date)
    : overviewDayLabel(bucket.date);

String _sectionDaysLabel(EnergyBucket bucket) =>
    overviewShortRange(bucket.date, bucket.days.last.date);

String _sectionDateLabel(EnergyBucket bucket) =>
    overviewLongRange(bucket.date, bucket.days.last.date);

String _balanceLabel(double? value) {
  if (value == null) return '—';
  final rounded = value.round();
  final sign = rounded < 0
      ? '−'
      : rounded > 0
      ? '+'
      : '';
  return '$sign${formatOverviewNumber(rounded.abs().toDouble())} kcal / den';
}

class _EnergySectionDialog extends StatelessWidget {
  const _EnergySectionDialog({required this.bucket});

  final EnergyBucket bucket;

  @override
  Widget build(BuildContext context) => OverviewDetailDialog(
    title: _sectionDateLabel(bucket),
    onClose: () => Navigator.pop(context),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Denní průměry', style: AppTextStyles.fieldLabel),
        const SizedBox(height: 4),
        AppEqualRow(
          gap: AppSpacing.smallGap,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OverviewAverageCard(
              label: 'Příjem',
              value: bucket.summary.intake.value,
              unit: 'kcal',
            ),
            OverviewAverageCard(
              label: 'Výdej',
              value: bucket.summary.expenditure.value,
              unit: 'kcal',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.smallGap),
        OverviewDailyTable(
          headings: const ['Příjem', 'Výdej'],
          days: [
            for (final day in bucket.days)
              (
                date: day.date,
                future: day.future,
                values: [day.intake, day.expenditure],
              ),
          ],
        ),
        OverviewStatColumns(
          label: const Text('Odhad bilance', style: AppTextStyles.fieldLabel),
          value: _balanceLabel(bucket.summary.balance.value),
          style: AppTextStyles.fieldLabel,
        ),
      ],
    ),
  );
}

class _EnergyDetails extends StatelessWidget {
  const _EnergyDetails({
    required this.bucket,
    required this.stats,
    required this.yearly,
  });

  final EnergyBucket bucket;
  final EnergyStatistics stats;
  final bool yearly;

  @override
  Widget build(BuildContext context) {
    final summary = bucket.summary;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.smallGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_bucketLabel(bucket, yearly), style: AppTextStyles.fieldLabel),
          if (bucket.future)
            const Text('Budoucí období', style: AppTextStyles.bodyMuted)
          else ...[
            if (yearly)
              const Text(
                'Průměry za dostupné dny měsíce',
                style: AppTextStyles.bodyMuted,
              ),
            OverviewGoalValue(
              label: 'Příjem',
              value: summary.intake.value,
              goal: stats.intakeGoal,
            ),
            OverviewGoalValue(
              label: 'Celkový výdej',
              value: summary.expenditure.value,
              goal: stats.expenditureGoal,
            ),
            if (summary.basalOnlyDays > 0)
              Text(
                yearly
                    ? 'Pouze bazální výdej: ${summary.basalOnlyDays} dní.'
                          '${summary.activity.days == 0 ? ' Aktivita: Bez záznamu.' : ''}'
                    : 'Odhad bazálního výdeje · Aktivita: Bez záznamu.',
                style: AppTextStyles.bodyMuted,
              ),
            if (summary.activity.value case final double activity)
              Text(
                '${yearly ? 'Průměr aktivního výdeje ze dnů se záznamem' : 'Zaznamenaný aktivní výdej'}: '
                '${formatOverviewNumber(activity, decimals: 2)} kcal',
                style: AppTextStyles.bodyMuted,
              ),
            if (summary.expenditure.days == 0 && summary.activity.days > 0)
              const Text(
                'Chybí údaje pro bazální výdej.',
                style: AppTextStyles.bodyMuted,
              ),
          ],
        ],
      ),
    );
  }
}
