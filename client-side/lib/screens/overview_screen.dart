import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/in_memory/weight_history.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_tokens.dart';
import '../widgets/bottom_navigation.dart';
import '../widgets/diary_date_header.dart';
import '../widgets/overview_activity_section.dart';
import '../widgets/overview_energy_section.dart';
import '../widgets/overview_hydration_section.dart';
import '../widgets/overview_macro_section.dart';
import '../widgets/overview_weight_card.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/primitives/app_segmented_tabs.dart';

extension on WeightPeriod {
  String get label => switch (this) {
    WeightPeriod.week => 'Týden',
    WeightPeriod.month => 'Měsíc',
    WeightPeriod.year => 'Rok',
  };

  DateTime startOf(DateTime date) => switch (this) {
    WeightPeriod.week => DateTime(
      date.year,
      date.month,
      date.day - date.weekday + 1,
    ),
    WeightPeriod.month => DateTime(date.year, date.month),
    WeightPeriod.year => DateTime(date.year),
  };

  // Use calendar days so a change of daylight saving time cannot shift a week.
  DateTime shift(DateTime start, int count) => switch (this) {
    WeightPeriod.week => DateTime(
      start.year,
      start.month,
      start.day + 7 * count,
    ),
    WeightPeriod.month => DateTime(start.year, start.month + count),
    WeightPeriod.year => DateTime(start.year + count),
  };

  String labelFor(DateTime start, DateTime end) => switch (this) {
    WeightPeriod.week => DiaryDateUtils.formatDateRange(start, end),
    WeightPeriod.month => DiaryDateUtils.formatMonthYear(start),
    WeightPeriod.year => '${start.year}',
  };
}

class OverviewScreen extends StatefulWidget {
  const OverviewScreen({
    super.key,
    this.onNavigationTap,
    this.currentDateProvider,
    this.userDatabase,
  });

  final ValueChanged<int>? onNavigationTap;
  final DateTime Function()? currentDateProvider;
  final UserDatabase? userDatabase;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  WeightPeriod _period = WeightPeriod.week;
  DateTime? _selectedStart;

  DateTime get _today =>
      DiaryDateUtils.dateOnly((widget.currentDateProvider ?? DateTime.now)());

  @override
  Widget build(BuildContext context) {
    final today = _today;
    final currentStart = _period.startOf(today);
    final selected = _selectedStart;
    final start = selected != null && selected.isBefore(currentStart)
        ? selected
        : currentStart;
    final next = _period.shift(start, 1);
    final end = DateTime(next.year, next.month, next.day - 1);

    return AppFormScaffold(
      useSafeAreaForBody: true,
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: 2,
        onTap: widget.onNavigationTap,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Přehled', style: AppTextStyles.screenTitle),
          const SizedBox(height: AppSpacing.itemGap),
          AppSegmentedTabs(
            tabs: [for (final period in WeightPeriod.values) period.label],
            selectedIndex: _period.index,
            activeColor: AppColors.green,
            activeTextColor: AppColors.white,
            inactiveTextColor: AppColors.darkGreen,
            onChanged: (index) => setState(() {
              _period = WeightPeriod.values[index];
              _selectedStart = null;
            }),
          ),
          Row(
            children: [
              IconButton(
                tooltip: 'Předchozí období',
                color: AppColors.green,
                icon: const Icon(CupertinoIcons.chevron_left, size: 16),
                onPressed: () => setState(() {
                  _selectedStart = _period.shift(start, -1);
                }),
              ),
              Expanded(
                child: Text(
                  _period.labelFor(start, end),
                  semanticsLabel: DiaryDateUtils.formatDateRange(start, end),
                  style: AppTextStyles.fieldLabel,
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: 'Následující období',
                color: AppColors.green,
                icon: const Icon(CupertinoIcons.chevron_right, size: 16),
                onPressed: next.isAfter(currentStart)
                    ? null
                    : () => setState(() {
                        _selectedStart = next.isBefore(_period.startOf(_today))
                            ? next
                            : null;
                      }),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.smallGap),
          OverviewWeightCard(
            database: widget.userDatabase ?? UserDatabase.instance,
            period: _period,
            start: start,
            end: end,
            today: today,
          ),
          const SizedBox(height: AppSpacing.smallGap),
          OverviewEnergySection(
            database: widget.userDatabase ?? UserDatabase.instance,
            period: _period,
            start: start,
            end: end,
            today: today,
          ),
          const SizedBox(height: AppSpacing.smallGap),
          OverviewMacroSection(
            database: widget.userDatabase ?? UserDatabase.instance,
            period: _period,
            start: start,
            end: end,
            today: today,
          ),
          const SizedBox(height: AppSpacing.smallGap),
          OverviewHydrationSection(
            database: widget.userDatabase ?? UserDatabase.instance,
            period: _period,
            start: start,
            end: end,
            today: today,
          ),
          const SizedBox(height: AppSpacing.smallGap),
          OverviewActivitySection(
            database: widget.userDatabase ?? UserDatabase.instance,
            period: _period,
            start: start,
            end: end,
            today: today,
          ),
        ],
      ),
    );
  }
}
