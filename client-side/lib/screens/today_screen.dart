import 'package:flutter/material.dart';

import '../database/food_database.dart';
import '../database/user_database.dart';
import '../models/in_memory/daily_summary_snapshot.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import '../widgets/app_tokens.dart';
import '../widgets/bottom_navigation.dart';
import '../widgets/daily_summary_card.dart';
import '../widgets/diary_action_flows.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/saved_notification.dart';

class TodayScreen extends StatefulWidget {
  final UserDatabase? userDatabase;
  final FoodDatabase? foodDatabase;
  final DateTime? selectedDate;
  final DateTime Function()? currentDateProvider;
  final FoodSearchService? foodSearchService;
  final DiaryEntryService? diaryEntryService;

  const TodayScreen({
    super.key,
    this.userDatabase,
    this.foodDatabase,
    this.selectedDate,
    this.currentDateProvider,
    this.foodSearchService,
    this.diaryEntryService,
  });

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  int _currentCardPage = 0; // 0 = Příjem, 1 = Výdej
  final int _selectedNavIndex = 0; // 0 = Dnes

  DailySummarySnapshot _summary = const DailySummarySnapshot();
  double? _overrideWaterLiters;

  UserDatabase get _userDb => widget.userDatabase ?? UserDatabase.instance;

  DateTime get _today => (widget.currentDateProvider ?? DateTime.now)();

  DateTime get _effectiveDate => widget.selectedDate ?? _today;

  String get _dateKey => DiaryActionFlows.formatDateKey(_effectiveDate);

  @override
  void initState() {
    super.initState();
    _loadDailyData();
  }

  Future<void> _loadDailyData() async {
    try {
      final snapshot = await DailySummarySnapshot.loadForDate(
        userDb: _userDb,
        foodDb: widget.foodDatabase,
        dateKey: _dateKey,
        today: _today,
        loadActivityLogs: false,
      );

      if (!mounted) return;
      setState(() {
        _summary = snapshot;
        _overrideWaterLiters = null;
      });
    } catch (_) {
      // Keep default values if database is unavailable in isolated widget tests.
    }
  }

  Future<void> _onAddDrinkPressed() async {
    final updatedLiters = await DiaryActionFlows.addDrink(
      context: context,
      userDb: _userDb,
      date: _effectiveDate,
    );
    if (updatedLiters == null || !mounted) return;
    setState(() {
      _overrideWaterLiters = updatedLiters;
    });
  }

  Future<void> _onAddFoodPressed() async {
    final savedEntry = await DiaryActionFlows.addFood(
      context: context,
      date: _effectiveDate,
      userDatabase: _userDb,
      foodSearchService: widget.foodSearchService,
      diaryEntryService: widget.diaryEntryService,
    );

    if (!mounted) return;
    await _loadDailyData();

    if (savedEntry != null && mounted) {
      setState(() {
        _currentCardPage = 0;
      });
      showSavedNotification(context, 'Jídlo bylo zapsáno do deníku.');
    }
  }

  Future<void> _onAddCustomFoodPressed() async {
    final savedEntry = await DiaryActionFlows.addCustomFood(
      context: context,
      date: _effectiveDate,
      userDatabase: widget.userDatabase,
      foodSearchService: widget.foodSearchService,
      diaryEntryService: widget.diaryEntryService,
    );

    if (!mounted) return;
    await _loadDailyData();

    if (savedEntry != null && mounted) {
      setState(() {
        _currentCardPage = 0;
      });
      showSavedNotification(context, 'Jídlo bylo zapsáno do deníku.');
    }
  }

  Future<void> _onAddActivityPressed() async {
    final result = await DiaryActionFlows.addActivity(
      context: context,
      userDb: _userDb,
      date: _effectiveDate,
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

  @override
  Widget build(BuildContext context) {
    return AppFormScaffold(
      bodyPadding: const EdgeInsets.symmetric(vertical: AppSpacing.pageVertical),
      useSafeAreaForBody: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Swipeable green summary carousel (Intake <-> Expenditure).
          DailySummaryCard(
            currentPage: _currentCardPage,
            onPageChanged: (index) {
              setState(() => _currentCardPage = index);
            },
            eatenKcal: _summary.eatenKcal,
            goalIntakeKcal: _summary.goalIntakeKcal,
            waterLiters: _overrideWaterLiters ?? _summary.waterLiters,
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

          const SizedBox(height: AppSpacing.sectionLarge),

          // Quick-logging action buttons.
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.pageHorizontal,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DiaryActionFlows.drinkButton(onTap: _onAddDrinkPressed),
                const SizedBox(height: AppSpacing.itemGap),
                DiaryActionFlows.foodButton(onTap: _onAddFoodPressed),
                const SizedBox(height: AppSpacing.itemGap),
                DiaryActionFlows.customFoodButton(
                  onTap: _onAddCustomFoodPressed,
                ),
                const SizedBox(height: AppSpacing.itemGap),
                DiaryActionFlows.activityButton(onTap: _onAddActivityPressed),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: _selectedNavIndex,
        onTap: (index) => DiaryActionFlows.handleBottomNavTap(
          context: context,
          currentIndex: _selectedNavIndex,
          targetIndex: index,
          userDatabase: widget.userDatabase,
          foodSearchService: widget.foodSearchService,
          diaryEntryService: widget.diaryEntryService,
          todayDate: widget.selectedDate,
        ),
      ),
    );
  }
}
