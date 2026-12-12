import 'package:flutter/material.dart';

import '../database/food_database.dart';
import '../database/user_database.dart';
import '../models/in_memory/daily_summary_snapshot.dart';
import '../models/tables/activity_log.dart';
import '../models/tables/diary_entry.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_tokens.dart';
import '../widgets/bottom_navigation.dart';
import '../widgets/daily_summary_card.dart';
import '../widgets/diary_action_flows.dart';
import '../widgets/diary_date_header.dart';
import '../widgets/diary_entry_section_card.dart';
import '../widgets/primitives/app_equal_row.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/saved_notification.dart';

/// Main Diary ("Deník") screen for browsing daily intake, expenditure,
/// fluid intake, and logged food/activity entries across calendar dates.
class DiaryMainScreen extends StatefulWidget {
  final UserDatabase? userDatabase;
  final FoodDatabase? foodDatabase;
  final FoodSearchService? foodSearchService;
  final DiaryEntryService? diaryEntryService;
  final DateTime? initialDate;
  final DateTime Function()? currentDateProvider;
  final String? initialNotification;

  const DiaryMainScreen({
    super.key,
    this.userDatabase,
    this.foodDatabase,
    this.foodSearchService,
    this.diaryEntryService,
    this.initialDate,
    this.currentDateProvider,
    this.initialNotification,
  });

  @override
  State<DiaryMainScreen> createState() => _DiaryMainScreenState();
}

class _DiaryMainScreenState extends State<DiaryMainScreen> {
  int _currentCardPage = 0; // 0 = Jídlo (Intake), 1 = Aktivity (Expenditure)
  int _loadToken = 0;

  late DateTime _selectedDate;

  DailySummarySnapshot _summary = const DailySummarySnapshot();

  UserDatabase get _userDb => widget.userDatabase ?? UserDatabase.instance;

  DateTime get _today =>
      DiaryDateUtils.dateOnly((widget.currentDateProvider ?? DateTime.now)());

  String get _dateKey => DiaryDateUtils.formatDateKey(_selectedDate);

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDate != null
        ? DiaryDateUtils.dateOnly(widget.initialDate!)
        : _today;
    _selectedDate = initial.isAfter(_today) ? _today : initial;
    _loadDailyData();
    if (widget.initialNotification != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showSavedNotification(context, widget.initialNotification!);
        }
      });
    }
  }

  Future<void> _loadDailyData() async {
    final token = ++_loadToken;
    final date = _dateKey;

    try {
      final snapshot = await DailySummarySnapshot.loadForDate(
        userDb: _userDb,
        dateKey: date,
        loadActivityLogs: true,
        includeBasalMetabolism: true,
      );

      if (!mounted || token != _loadToken) return;
      setState(() {
        _summary = snapshot;
      });
    } catch (_) {
      // Keep current state if database is unavailable in isolated widget tests.
    }
  }

  Future<Set<String>> _loadDatesWithEntriesInMonth(int year, int month) async {
    final filter = _currentCardPage == 0
        ? DiaryMonthEntryFilter.intake
        : DiaryMonthEntryFilter.expenditure;
    try {
      return await _userDb.getDatesWithEntriesInMonth(
        year,
        month,
        filter: filter,
      );
    } catch (_) {
      return const {};
    }
  }

  void _selectDate(DateTime date) {
    final normalized = DiaryDateUtils.dateOnly(date);
    final clamped = normalized.isAfter(_today) ? _today : normalized;
    if (DiaryDateUtils.isSameDay(clamped, _selectedDate)) return;

    setState(() {
      _selectedDate = clamped;
    });
    _loadDailyData();
  }

  void _onPreviousDay() {
    _selectDate(
      DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day - 1),
    );
  }

  void _onNextDay() {
    if (!DiaryDateUtils.dateOnly(_selectedDate).isBefore(_today)) return;
    _selectDate(
      DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day + 1),
    );
  }

  void _onBackToToday() {
    _selectDate(_today);
  }

  Future<void> _onOpenCalendar() async {
    final picked = await showDiaryDatePickerDialog(
      context: context,
      initialDate: _selectedDate,
      today: _today,
      loadDatesWithEntries: _loadDatesWithEntriesInMonth,
    );
    if (picked != null && mounted) {
      _selectDate(picked);
    }
  }

  Future<void> _onAddDrinkPressed() async {
    final updatedLiters = await DiaryActionFlows.addDrink(
      context: context,
      userDb: _userDb,
      date: _selectedDate,
    );
    if (updatedLiters == null || !mounted) return;
    await _loadDailyData();
  }

  Future<void> _handleFoodLogged(DiaryEntry? savedEntry) async {
    if (!mounted) return;
    await _loadDailyData();

    if (savedEntry != null && mounted) {
      setState(() {
        _currentCardPage = 0;
      });
      showSavedNotification(context, 'Jídlo bylo zapsáno do deníku.');
    }
  }

  Future<void> _onAddFoodPressed() async {
    final savedEntry = await DiaryActionFlows.addFood(
      context: context,
      date: _selectedDate,
      userDatabase: _userDb,
      foodDatabase: widget.foodDatabase,
      foodSearchService: widget.foodSearchService,
      diaryEntryService: widget.diaryEntryService,
    );
    await _handleFoodLogged(savedEntry);
  }

  Future<void> _onAddCustomFoodPressed() async {
    final savedEntry = await DiaryActionFlows.addCustomFood(
      context: context,
      date: _selectedDate,
      userDatabase: widget.userDatabase,
      foodSearchService: widget.foodSearchService,
      diaryEntryService: widget.diaryEntryService,
    );
    await _handleFoodLogged(savedEntry);
  }

  Future<void> _onAddActivityPressed() async {
    final result = await DiaryActionFlows.addActivity(
      context: context,
      userDb: _userDb,
      date: _selectedDate,
      injectedDatabase: widget.userDatabase,
    );

    if (!mounted) return;
    await _loadDailyData();

    if (result != null && mounted) {
      setState(() {
        _currentCardPage = 1;
      });
      showSavedNotification(context, 'Aktivita byla zapsána do deníku.');
    }
  }

  void _showDeleteError() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Záznam se nepodařilo smazat.'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  Future<bool> _confirmDeleteDiaryEntry(DiaryEntry entry) async {
    final id = entry.id;
    if (id == null) return false;
    try {
      final deletedRows = await _userDb.deleteDiaryEntry(id);
      return deletedRows > 0;
    } catch (_) {
      if (mounted) _showDeleteError();
      return false;
    }
  }

  void _onDiaryEntryDismissed(DiaryEntry entry) {
    setState(() {
      _summary = _summary.withoutDiaryEntry(entry);
    });
    _loadDailyData();
  }

  Future<bool> _confirmDeleteActivityLog(ActivityLog log) async {
    final id = log.id;
    if (id == null) return false;
    try {
      final deletedRows = await _userDb.deleteActivityLog(id);
      return deletedRows > 0;
    } catch (_) {
      if (mounted) _showDeleteError();
      return false;
    }
  }

  void _onActivityLogDismissed(ActivityLog log) {
    setState(() {
      _summary = _summary.withoutActivityLog(log);
    });
    _loadDailyData();
  }

  Future<void> _onEditDiaryEntry(DiaryEntry entry) async {
    final normalizedEntry = entry.isFluidIntake && entry.unit == 'g'
        ? entry.copyWith(unit: 'ml')
        : entry;
    final updated = await DiaryActionFlows.editFood(
      context: context,
      entry: normalizedEntry,
      userDatabase: _userDb,
      foodDatabase: widget.foodDatabase,
      diaryEntryService: widget.diaryEntryService,
    );

    if (!mounted) return;
    await _loadDailyData();

    if (updated != null && mounted) {
      showSavedNotification(context, 'Změny byly uloženy.');
    }
  }

  Future<void> _onEditActivityLog(ActivityLog log) async {
    final updated = await DiaryActionFlows.editActivity(
      context: context,
      userDb: _userDb,
      log: log,
      injectedDatabase: widget.userDatabase,
    );

    if (!mounted) return;
    await _loadDailyData();

    if (updated != null && mounted) {
      showSavedNotification(context, 'Změny byly uloženy.');
    }
  }

  static String _formatAmount(double amount) {
    if (amount == amount.roundToDouble()) {
      return amount.toInt().toString();
    }
    return amount.toStringAsFixed(1).replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final minHeightForPinnedHeader = 400.0 + textScaler.scale(150.0);

    return AppFormScaffold(
      scrollable: false,
      bodyPadding: EdgeInsets.zero,
      useSafeAreaForBody: true,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final pinTopControls =
              constraints.maxHeight >= minHeightForPinnedHeader;
          final entrySlivers = [
            if (_currentCardPage == 0)
              ..._buildFoodEntrySlivers()
            else
              ..._buildActivitySlivers(),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
          ];

          if (pinTopControls) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTopControls(),
                Expanded(
                  child: CustomScrollView(slivers: entrySlivers),
                ),
              ],
            );
          }

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _buildTopControls()),
              ...entrySlivers,
            ],
          );
        },
      ),
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: 1,
        onTap: (index) => DiaryActionFlows.handleBottomNavTap(
          context: context,
          currentIndex: 1,
          targetIndex: index,
          userDatabase: widget.userDatabase,
          foodDatabase: widget.foodDatabase,
          foodSearchService: widget.foodSearchService,
          diaryEntryService: widget.diaryEntryService,
        ),
      ),
    );
  }

  Widget _buildTopControls() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageHorizontal,
            8,
            AppSpacing.pageHorizontal,
            0,
          ),
          child: DiaryDateHeader(
            selectedDate: _selectedDate,
            today: _today,
            onPreviousDay: _onPreviousDay,
            onNextDay: _onNextDay,
            onBackToToday: _onBackToToday,
            onOpenCalendar: _onOpenCalendar,
          ),
        ),
        const SizedBox(height: 10),
        DailySummaryCard(
          currentPage: _currentCardPage,
          onPageChanged: (index) {
            setState(() => _currentCardPage = index);
          },
          eatenKcal: _summary.eatenKcal,
          goalIntakeKcal: _summary.goalIntakeKcal,
          waterLiters: _summary.waterLiters,
          otherDrinksLiters: _summary.otherDrinksLiters,
          goalLiters: _summary.goalLiters,
          proteinGrams: _summary.proteinGrams,
          proteinGoal: _summary.proteinGoal,
          carbsGrams: _summary.carbsGrams,
          carbsGoal: _summary.carbsGoal,
          fatGrams: _summary.fatGrams,
          fatGoal: _summary.fatGoal,
          basalKcal: _summary.basalKcal,
          activityKcal: _summary.activityKcal,
          goalExpenditureKcal: _summary.goalExpenditureKcal,
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontal,
          ),
          child: _currentCardPage == 0
              ? AppEqualRow(
                  gap: AppSpacing.smallGap,
                  children: [
                    DiaryActionFlows.compactDrinkButton(
                      onTap: _onAddDrinkPressed,
                    ),
                    DiaryActionFlows.compactFoodButton(
                      onTap: _onAddFoodPressed,
                    ),
                    DiaryActionFlows.compactCustomFoodButton(
                      onTap: _onAddCustomFoodPressed,
                    ),
                  ],
                )
              : DiaryActionFlows.compactActivityButton(
                  onTap: _onAddActivityPressed,
                ),
        ),
        const SizedBox(height: 10),
        const Divider(height: 1, thickness: 1, color: AppColors.border),
      ],
    );
  }

  List<Widget> _buildFoodEntrySlivers() {
    if (_summary.diaryEntries.isEmpty) {
      return const [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.pageHorizontal,
            14,
            AppSpacing.pageHorizontal,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: DiaryEmptyStateCard(
              icon: Icons.restaurant_menu,
              title: 'Žádné záznamy jídla',
              subtitle: 'Pro tento den zatím nemáte žádná zapsaná jídla.',
            ),
          ),
        ),
      ];
    }

    final grouped = <String, List<DiaryEntry>>{};
    for (final entry in _summary.diaryEntries) {
      final key = DiaryEntry.allowedMealTypes.contains(entry.mealType)
          ? entry.mealType
          : DiaryEntry.other;
      grouped.putIfAbsent(key, () => <DiaryEntry>[]).add(entry);
    }

    final orderedCategories = DiaryEntry.allowedMealTypes
        .where((type) => (grouped[type] ?? const []).isNotEmpty)
        .toList();

    return [
      for (final mealType in orderedCategories)
        _buildFoodCategorySliver(mealType, grouped[mealType]!),
    ];
  }

  Widget _buildFoodCategorySliver(String mealType, List<DiaryEntry> items) {
    final totalKcal = items.fold<double>(0.0, (sum, e) => sum + e.kcal);

    return DiaryStickySection(
      key: ValueKey('diary_food_section_$mealType'),
      title: mealType,
      totalKcalText: '${totalKcal.round()}',
      accentColor: AppColors.green,
      items: [
        for (final entry in items)
          DiaryEntryItemData(
            dismissKey: entry.id != null
                ? ValueKey('diary_food_item_${entry.id}')
                : ObjectKey(entry),
            title: entry.foodName,
            subtitle:
                '${_formatAmount(entry.amount)} ${entry.isFluidIntake && entry.unit == 'g' ? 'ml' : entry.unit}',
            kcalText: '${entry.kcal.round()}',
            kcalColor: AppColors.green,
            backgroundColor:
                entry.isFluidIntake ? AppColors.fluidEntryBg : AppColors.foodCardBg,
            inlineBadgeIcon: entry.isFluidIntake ? Icons.water_drop : null,
            inlineBadgeColor: AppColors.fluidEntryIcon,
            inlineBadgeLabel:
                entry.isFluidIntake ? 'Počítá se do tekutin' : null,
            leadingActionIcon: Icons.edit_outlined,
            leadingActionIconColor: AppColors.summaryMuted,
            onTap: () => _onEditDiaryEntry(entry),
            confirmDismiss: (_) => _confirmDeleteDiaryEntry(entry),
            onDismissed: () => _onDiaryEntryDismissed(entry),
          ),
      ],
    );
  }

  List<Widget> _buildActivitySlivers() {
    final activities = _summary.activityLogs;
    if (activities.isEmpty) {
      return const [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.pageHorizontal,
            14,
            AppSpacing.pageHorizontal,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: DiaryEmptyStateCard(
              icon: Icons.directions_run,
              title: 'Žádné záznamy aktivit',
              subtitle: 'Pro tento den zatím nemáte žádné zapsané aktivity.',
            ),
          ),
        ),
      ];
    }

    return [
      DiaryStickySection(
        key: const ValueKey('diary_activities_section'),
        title: 'Aktivity',
        totalKcalText: '${_summary.activityKcal.round()}',
        accentColor: AppColors.activityAmber,
        items: [
          for (final ActivityLog log in activities)
            DiaryEntryItemData(
              dismissKey: log.id != null
                  ? ValueKey('diary_activity_item_${log.id}')
                  : ObjectKey(log),
              title: log.activityName,
              subtitle: log.distanceKm != null
                  ? '${log.durationMinutes} min · ${_formatAmount(log.distanceKm!)} km'
                  : '${log.durationMinutes} min',
              kcalText: '${log.burnedKcal.round()}',
              kcalColor: AppColors.activityAmber,
              backgroundColor: AppColors.foodCardBg,
              leadingActionIcon: Icons.edit_outlined,
              leadingActionIconColor: AppColors.summaryMuted,
              onTap: () => _onEditActivityLog(log),
              confirmDismiss: (_) => _confirmDeleteActivityLog(log),
              onDismissed: () => _onActivityLogDismissed(log),
            ),
        ],
      ),
    ];
  }
}
