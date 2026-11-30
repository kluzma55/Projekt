import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../database/user_database.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_tokens.dart';
import '../widgets/bottom_navigation.dart';
import '../widgets/daily_progress_rings.dart';
import '../widgets/primitives/app_bottom_sheet.dart';
import '../widgets/primitives/app_card.dart';
import '../widgets/primitives/app_equal_row.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/primitives/app_selectable_button.dart';
import '../widgets/primitives/app_text_field.dart';
import '../widgets/saved_notification.dart';
import 'catalog_activity_screen.dart';
import 'custom_activity_screen.dart';
import '../models/tables/activity_log.dart';
import '../models/tables/diary_entry.dart';
import 'food_search_screen.dart';

class TodayScreen extends StatefulWidget {
  final UserDatabase? userDatabase;
  final DateTime? selectedDate;
  final FoodSearchService? foodSearchService;
  final DiaryEntryService? diaryEntryService;

  const TodayScreen({
    super.key,
    this.userDatabase,
    this.selectedDate,
    this.foodSearchService,
    this.diaryEntryService,
  });

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  final PageController _pageController = PageController();
  int _currentCardPage = 0;
  final List<double> _cardPageHeights = [220.0, 195.0]; // 0 = Příjem, 1 = Výdej
  int _selectedNavIndex = 0; // 0 = Dnes

  double eatenKcal = 0;
  double goalIntakeKcal = 1950;
  double waterLiters = 0;
  double otherDrinksLiters = 0;
  double goalLiters = 2.0;

  double proteinGrams = 0;
  double proteinGoal = 120;
  double carbsGrams = 0;
  double carbsGoal = 225;
  double fatGrams = 0;
  double fatGoal = 65;

  double basalKcal = 0;
  double activityKcal = 0;
  double goalExpenditureKcal = 2500;

  UserDatabase get _userDb => widget.userDatabase ?? UserDatabase.instance;

  DateTime get _effectiveDate => widget.selectedDate ?? DateTime.now();

  String get _dateKey {
    final d = _effectiveDate;
    final year = d.year.toString().padLeft(4, '0');
    final month = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  @override
  void initState() {
    super.initState();
    _loadDailyData();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadDailyData() async {
    try {
      final date = _dateKey;
      final entries = await _userDb.getDiaryEntriesByDate(date);
      final hydration = await _userDb.getHydrationSummaryByDate(date);
      final burned = await _userDb.getTotalBurnedKcalByDate(date);
      final profile = await _userDb.getUserProfile();

      double kcal = 0;
      double protein = 0;
      double carbs = 0;
      double fat = 0;
      for (final entry in entries) {
        kcal += entry.kcal;
        protein += entry.proteinG;
        carbs += entry.carbsG;
        fat += entry.fatG;
      }

      if (!mounted) return;
      setState(() {
        eatenKcal = kcal;
        proteinGrams = protein;
        carbsGrams = carbs;
        fatGrams = fat;
        waterLiters = hydration.pureWaterMl / 1000.0;
        otherDrinksLiters = hydration.otherDrinksMl / 1000.0;
        activityKcal = burned;
        if (profile != null) {
          goalIntakeKcal = profile.dailyKcalGoal;
          proteinGoal = profile.dailyProteinGoal;
          carbsGoal = profile.dailyCarbsGoal;
          fatGoal = profile.dailyFatGoal;
          goalLiters = profile.dailyWaterGoalMl / 1000.0;
        }
      });
    } catch (_) {
      // Keep default values if database is unavailable in isolated widget tests.
    }
  }

  Future<void> _onAddDrinkPressed() async {
    final result = await showAppBottomSheet<_DrinkAdjustment>(
      context: context,
      builder: (_) => const _DrinkIntakeBottomSheet(),
    );

    if (result == null || !mounted) return;

    final deltaMl = result.isAdd ? result.ml.toDouble() : -result.ml.toDouble();
    final updatedMl = await _userDb.adjustPureWater(
      date: _dateKey,
      deltaMl: deltaMl,
    );
    if (!mounted) return;
    setState(() {
      waterLiters = updatedMl / 1000.0;
    });
  }

  Future<void> _onAddFoodPressed() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final savedEntry = await Navigator.push<DiaryEntry>(
      context,
      MaterialPageRoute(
        builder: (context) => FoodSearchScreen(
          selectedDate: _effectiveDate,
          foodSearchService: widget.foodSearchService,
          diaryEntryService: widget.diaryEntryService,
        ),
      ),
    );

    if (!mounted) return;
    await _loadDailyData();

    if (savedEntry != null && mounted) {
      setState(() {
        _currentCardPage = 0;
      });
      _pageController.animateToPage(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      showSavedNotification(context, 'Zapsáno do deníku');
    }
  }

  Future<void> _onAddActivityPressed() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    bool showCatalog = true;
    final result = await Navigator.push<ActivityLog>(
      context,
      MaterialPageRoute(
        builder: (context) => StatefulBuilder(
          builder: (context, setScreenState) {
            if (showCatalog) {
              return CatalogActivityScreen(
                selectedDate: _effectiveDate,
                userDatabase: widget.userDatabase,
                onSave: (ActivityLog activity) async {
                  await _userDb.insertActivityLog(activity);
                },
                onCustomActivity: () {
                  setScreenState(() => showCatalog = false);
                },
              );
            }
            return CustomActivityScreen(
              selectedDate: _effectiveDate,
              onSave: (ActivityLog activity) async {
                await _userDb.insertActivityLog(activity);
              },
              onCatalogActivity: () {
                setScreenState(() => showCatalog = true);
              },
            );
          },
        ),
      ),
    );

    if (!mounted) return;
    await _loadDailyData();

    if (result != null && mounted) {
      setState(() {
        _currentCardPage = 1;
      });
      _pageController.animateToPage(
        1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      showSavedNotification(context, 'Aktivita byla zapsána do deníku.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppFormScaffold(
      useSafeAreaForBody: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Nadpis se mění podle aktivní stránky karty
          Text(
            _currentCardPage == 0 ? 'Můj denní příjem' : 'Můj denní výdej',
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2B24),
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),

          // Hlavní zelená karta se swipováním (Příjem <-> Výdej)
          Container(
            decoration: BoxDecoration(
              color: AppColors.lightGreen,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  height: _cardPageHeights[_currentCardPage],
                  child: ClipRect(
                    child: PageView(
                      controller: _pageController,
                      onPageChanged: (index) {
                        setState(() => _currentCardPage = index);
                      },
                      children: [
                        _wrapMeasurableCardPage(0, _buildIntakeCardContent()),
                        _wrapMeasurableCardPage(
                          1,
                          _buildExpenditureCardContent(),
                        ),
                      ],
                    ),
                  ),
                ),
                // Indikační tečky dole v kartě
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(2, (index) {
                      final isActive = _currentCardPage == index;
                      return GestureDetector(
                        onTap: () => _pageController.animateToPage(
                          index,
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeInOut,
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isActive
                                ? AppColors.green
                                : AppColors.green.withValues(alpha: 0.28),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // Tři funkční akční čudlíky
          _ActionRowButton(
            icon: Icons.water_drop_outlined,
            iconBgColor: AppColors.softBlue,
            accentColor: AppColors.waterBlue,
            label: 'Pitný režim',
            onTap: _onAddDrinkPressed,
          ),
          const SizedBox(height: AppSpacing.itemGap),
          _ActionRowButton(
            icon: Icons.restaurant,
            iconBgColor: const Color(0xFFE0E8D7),
            accentColor: AppColors.green,
            label: 'Zapsat jídlo',
            onTap: _onAddFoodPressed,
          ),
          const SizedBox(height: AppSpacing.itemGap),
          _ActionRowButton(
            icon: Icons.fitness_center,
            iconBgColor: const Color(0xFFF1E8D6),
            accentColor: const Color(0xFFB78B3A),
            label: 'Zapsat aktivity',
            onTap: _onAddActivityPressed,
          ),
        ],
      ),
      footer: AppBottomNavigation(
        selectedIndex: _selectedNavIndex,
        onTap: (index) {
          setState(() => _selectedNavIndex = index);
        },
      ),
    );
  }

  Widget _wrapMeasurableCardPage(int pageIndex, Widget child) {
    return OverflowBox(
      minHeight: 0,
      maxHeight: double.infinity,
      alignment: Alignment.topCenter,
      child: _HeightReporter(
        onHeightChanged: (height) {
          if ((_cardPageHeights[pageIndex] - height).abs() > 0.5 && mounted) {
            setState(() => _cardPageHeights[pageIndex] = height);
          }
        },
        child: child,
      ),
    );
  }

  Widget _buildRingsSummaryRow({
    required Widget ring,
    required List<Widget> details,
  }) {
    return AppEqualRow(
      gap: 16,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: ring,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: details,
          ),
        ),
      ],
    );
  }

  /// Karta 0: Můj denní příjem
  Widget _buildIntakeCardContent() {
    final waterMl = (waterLiters * 1000).round();
    final otherDrinksMl = (otherDrinksLiters * 1000).round();
    final totalDrinksMl = waterMl + otherDrinksMl;
    final goalDrinksMl = (goalLiters * 1000).round();

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildRingsSummaryRow(
            ring: IntakeRingsWidget(
              eatenKcal: eatenKcal,
              goalKcal: goalIntakeKcal,
              waterLiters: waterLiters,
              otherDrinksLiters: otherDrinksLiters,
              goalLiters: goalLiters,
            ),
            details: [
                    const Text(
                      'Snědeno',
                      style: TextStyle(fontSize: 13, color: Color(0xFF5A665E)),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: RichText(
                        maxLines: 1,
                        text: TextSpan(
                          style: const TextStyle(color: Color(0xFF1F2B24)),
                          children: [
                            TextSpan(
                              text: '${eatenKcal.round()} ',
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            TextSpan(
                              text: '/ ${goalIntakeKcal.round()} kcal',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Tekutiny',
                      style: TextStyle(fontSize: 13, color: Color(0xFF5A665E)),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: RichText(
                        maxLines: 1,
                        text: TextSpan(
                          style: const TextStyle(color: Color(0xFF1F2B24)),
                          children: [
                            TextSpan(
                              text: '$totalDrinksMl ',
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            TextSpan(
                              text: '/ $goalDrinksMl ml',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _LegendDot(
                            color: AppColors.waterBlue,
                            text: 'voda $waterMl ml',
                          ),
                          const SizedBox(height: 2),
                          _LegendDot(
                            color: AppColors.lightBlue,
                            text: 'ostatní $otherDrinksMl ml',
                          ),
                        ],
                      ),
                    ),
                  ],
          ),
          const SizedBox(height: 16),
          AppEqualRow(
            gap: AppSpacing.itemGap,
            children: [
              _MacroBar(
                label: 'Bílkoviny',
                current: proteinGrams,
                goal: proteinGoal,
                color: AppBottomNavigation.green,
              ),
              _MacroBar(
                label: 'Sacharidy',
                current: carbsGrams,
                goal: carbsGoal,
                color: const Color(0xFFB78B3A),
              ),
              _MacroBar(
                label: 'Tuky',
                current: fatGrams,
                goal: fatGoal,
                color: const Color(0xFF9C5447),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Karta 1: Můj denní výdej
  Widget _buildExpenditureCardContent() {
    final totalExpenditure = basalKcal + activityKcal;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildRingsSummaryRow(
            ring: ExpenditureRingWidget(
              basalKcal: basalKcal,
              activityKcal: activityKcal,
              goalKcal: goalExpenditureKcal,
            ),
            details: [
              const Text(
                'Celkový výdej',
                style: TextStyle(fontSize: 13, color: Color(0xFF5A665E)),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${totalExpenditure.round()} kcal',
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1F2B24),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Denní cíl',
                style: TextStyle(fontSize: 13, color: Color(0xFF5A665E)),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${goalExpenditureKcal.round()} kcal',
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1F2B24),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          AppEqualRow(
            gap: AppSpacing.itemGap,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const _LegendDot(
                    color: Color(0xFFB78B3A),
                    text: 'Bazální metabolismus',
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${basalKcal.round()} kcal',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB78B3A),
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const _LegendDot(
                    color: Color(0xFFA8474F),
                    text: 'Aktivity',
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${activityKcal.round()} kcal',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFA8474F),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String text;

  const _LegendDot({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              maxLines: 1,
              style: const TextStyle(fontSize: 11, color: Color(0xFF5A665E)),
            ),
          ),
        ),
      ],
    );
  }
}

class _MacroBar extends StatelessWidget {
  final String label;
  final double current;
  final double goal;
  final Color color;

  const _MacroBar({
    required this.label,
    required this.current,
    required this.goal,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final progress = goal > 0 ? (current / goal).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Color(0xFF5A665E)),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: RichText(
            maxLines: 1,
            text: TextSpan(
              style: const TextStyle(fontSize: 11, color: Color(0xFF1F2B24)),
              children: [
                TextSpan(
                  text: '${current.round()}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                TextSpan(
                  text: ' / ${goal.round()} g',
                  style: const TextStyle(color: Color(0xFF6E7A72)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 4,
            backgroundColor: const Color(0xFFD6DDD0),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _ActionRowButton extends StatelessWidget {
  final IconData icon;
  final Color iconBgColor;
  final Color accentColor;
  final String label;
  final VoidCallback onTap;

  const _ActionRowButton({
    required this.icon,
    required this.iconBgColor,
    required this.accentColor,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg,
      borderRadius: BorderRadius.circular(AppRadii.button),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.button),
        child: AppCard(
          backgroundColor: Colors.transparent,
          borderRadius: AppRadii.button,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: accentColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
              Icon(Icons.add, size: 22, color: accentColor),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrinkAdjustment {
  final int ml;
  final bool isAdd;

  const _DrinkAdjustment({
    required this.ml,
    required this.isAdd,
  });
}

class _DrinkIntakeBottomSheet extends StatefulWidget {
  const _DrinkIntakeBottomSheet();

  @override
  State<_DrinkIntakeBottomSheet> createState() =>
      _DrinkIntakeBottomSheetState();
}

class _DrinkIntakeBottomSheetState extends State<_DrinkIntakeBottomSheet> {
  static const List<int> _presetsMl = [100, 250, 500];
  static const int _maxEntryMl = 20000;
  static const int _maxInputDigits = 5;

  final TextEditingController _customController = TextEditingController();
  final FocusNode _customFocusNode = FocusNode();

  int? _selectedPresetMl;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _customFocusNode.addListener(_onCustomFocusChanged);
  }

  @override
  void dispose() {
    _customFocusNode.removeListener(_onCustomFocusChanged);
    _customFocusNode.dispose();
    _customController.dispose();
    super.dispose();
  }

  void _onCustomFocusChanged() {
    setState(() {
      if (_customFocusNode.hasFocus) {
        _selectedPresetMl = null;
        _errorText = null;
      }
    });
  }

  void _selectPreset(int ml) {
    _customFocusNode.unfocus();
    _customController.clear();
    setState(() {
      _selectedPresetMl = ml;
      _errorText = null;
    });
  }

  void _submit({required bool isAdd}) {
    final trimmed = _customController.text.trim();
    final int? amountMl = _selectedPresetMl ?? int.tryParse(trimmed);

    if (amountMl == null || amountMl <= 0) {
      setState(() {
        _errorText = _selectedPresetMl == null && trimmed.isEmpty
            ? 'Vyberte nebo zadejte množství v ml'
            : 'Zadejte platné číslo';
      });
      return;
    }

    if (isAdd && amountMl > _maxEntryMl) {
      setState(() {
        _errorText = 'Maximální množství je $_maxEntryMl ml';
      });
      return;
    }

    Navigator.pop(
      context,
      _DrinkAdjustment(
        ml: amountMl,
        isAdd: isAdd,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCustomActive =
        _customFocusNode.hasFocus || _customController.text.trim().isNotEmpty;

    return AppBottomSheet(
      title: 'Přidat tekutiny',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tlačítka výběru množství: 100 ml, 250 ml, 500 ml
          AppEqualRow(
            gap: 10,
            children: [
              for (final ml in _presetsMl)
                AppSelectableButton(
                  key: ValueKey('water_preset_$ml'),
                  selected: _selectedPresetMl == ml,
                  onPressed: () => _selectPreset(ml),
                  selectedBackgroundColor: AppColors.softBlue,
                  selectedBorderColor: AppColors.waterBlue,
                  child: Text(
                    '$ml ml',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: AppSpacing.itemGap),

          // Pole pro vlastní množství
          AppTextField(
            fieldKey: const ValueKey('water_custom_amount_field'),
            controller: _customController,
            focusNode: _customFocusNode,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              FilteringTextInputFormatter.deny(RegExp(r'^0+')),
              LengthLimitingTextInputFormatter(_maxInputDigits),
            ],
            style: const TextStyle(
              color: AppColors.darkGreen,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            onTap: () {
              setState(() {
                _selectedPresetMl = null;
                _errorText = null;
              });
            },
            onChanged: (_) {
              setState(() {
                _selectedPresetMl = null;
                _errorText = null;
              });
            },
            hintText: 'vlastní množství | 350 ml',
            suffixText: _customController.text.isNotEmpty ? 'ml' : null,
            suffixStyle: const TextStyle(
              color: AppColors.darkGreen,
              fontWeight: FontWeight.w600,
            ),
            errorText: _errorText,
            fillColor: isCustomActive ? AppColors.softBlue : AppColors.white,
            borderColor:
                isCustomActive ? AppColors.waterBlue : AppColors.border,
            focusedBorderColor: AppColors.waterBlue,
            borderRadius: AppRadii.chip,
            borderWidth: isCustomActive ? 1.8 : 1.0,
            focusedBorderWidth: 1.8,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
          ),

          const SizedBox(height: AppSpacing.itemGap),

          // Tlačítka + (přidat) a - (odebrat)
          AppEqualRow(
            gap: AppSpacing.itemGap,
            itemHeight: 52,
            children: [
              _buildAdjustButton(
                key: const ValueKey('water_add_button'),
                icon: Icons.add,
                tooltip: 'Přidat tekutiny',
                onPressed: () => _submit(isAdd: true),
              ),
              _buildAdjustButton(
                key: const ValueKey('water_remove_button'),
                icon: Icons.remove,
                tooltip: 'Odebrat tekutiny',
                onPressed: () => _submit(isAdd: false),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAdjustButton({
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton(
      key: key,
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.waterBlue,
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      child: Icon(
        icon,
        size: 28,
        color: AppColors.waterBlue,
        semanticLabel: tooltip,
      ),
    );
  }
}

class _HeightReporter extends StatefulWidget {
  final ValueChanged<double> onHeightChanged;
  final Widget child;

  const _HeightReporter({
    required this.onHeightChanged,
    required this.child,
  });

  @override
  State<_HeightReporter> createState() => _HeightReporterState();
}

class _HeightReporterState extends State<_HeightReporter> {
  double? _lastHeight;

  void _scheduleReport() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final height = context.size?.height;
      if (height == null) return;
      if (_lastHeight == null || (height - _lastHeight!).abs() > 0.5) {
        _lastHeight = height;
        widget.onHeightChanged(height);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _scheduleReport();
  }

  @override
  void didUpdateWidget(covariant _HeightReporter oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleReport();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}