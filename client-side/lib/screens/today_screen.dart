import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../database/user_database.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/bottom_navigation.dart';
import '../widgets/daily_progress_rings.dart';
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
  int _currentCardPage = 0; // 0 = Příjem, 1 = Výdej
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
    final result = await showModalBottomSheet<_DrinkAdjustment>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
    }
  }

  Future<void> _onAddActivityPressed() async {
    bool showCatalog = true;
    final result = await Navigator.push<ActivityLog>(
      context,
      MaterialPageRoute(
        builder: (context) => StatefulBuilder(
          builder: (context, setScreenState) {
            if (showCatalog) {
              return CatalogActivityScreen(
                selectedDate: _effectiveDate,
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
    }
  }

  @override
  Widget build(BuildContext context) {
    const bgCream = AppBottomNavigation.background;
    const cardSage = AppBottomNavigation.lightGreen;
    const darkGreen = AppBottomNavigation.green;

    return Scaffold(
      backgroundColor: bgCream,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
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
              const SizedBox(height: 16),

              // Hlavní zelená karta se swipováním (Příjem <-> Výdej)
              Container(
                height: 260,
                decoration: BoxDecoration(
                  color: cardSage,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: PageView(
                        controller: _pageController,
                        onPageChanged: (index) {
                          setState(() => _currentCardPage = index);
                        },
                        children: [
                          _buildIntakeCardContent(),
                          _buildExpenditureCardContent(),
                        ],
                      ),
                    ),
                    // Indikační tečky dole v kartě
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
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
                                    ? darkGreen
                                    : darkGreen.withValues(alpha: 0.28),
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
              const SizedBox(height: 12),
              _ActionRowButton(
                icon: Icons.restaurant,
                iconBgColor: const Color(0xFFE0E8D7),
                accentColor: darkGreen,
                label: 'Zapsat jídlo',
                onTap: _onAddFoodPressed,
              ),
              const SizedBox(height: 12),
              _ActionRowButton(
                icon: Icons.fitness_center,
                iconBgColor: const Color(0xFFF1E8D6),
                accentColor: const Color(0xFFB78B3A),
                label: 'Zapsat aktivity',
                onTap: _onAddActivityPressed,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: _selectedNavIndex,
        onTap: (index) {
          setState(() => _selectedNavIndex = index);
        },
      ),
    );
  }

  /// Karta 0: Můj denní příjem
  Widget _buildIntakeCardContent() {
    final waterMl = (waterLiters * 1000).round();
    final otherDrinksMl = (otherDrinksLiters * 1000).round();
    final totalDrinksMl = waterMl + otherDrinksMl;
    final goalDrinksMl = (goalLiters * 1000).round();

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              IntakeRingsWidget(
                eatenKcal: eatenKcal,
                goalKcal: goalIntakeKcal,
                waterLiters: waterLiters,
                otherDrinksLiters: otherDrinksLiters,
                goalLiters: goalLiters,
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Snědeno',
                      style: TextStyle(fontSize: 13, color: Color(0xFF5A665E)),
                    ),
                    RichText(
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
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: _MacroBar(
                  label: 'Bílkoviny',
                  current: proteinGrams,
                  goal: proteinGoal,
                  color: AppBottomNavigation.green,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MacroBar(
                  label: 'Sacharidy',
                  current: carbsGrams,
                  goal: carbsGoal,
                  color: const Color(0xFFB78B3A),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MacroBar(
                  label: 'Tuky',
                  current: fatGrams,
                  goal: fatGoal,
                  color: const Color(0xFF9C5447),
                ),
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
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              ExpenditureRingWidget(
                basalKcal: basalKcal,
                activityKcal: activityKcal,
                goalKcal: goalExpenditureKcal,
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Celkový výdej',
                      style: TextStyle(fontSize: 13, color: Color(0xFF5A665E)),
                    ),
                    Text(
                      '${totalExpenditure.round()} kcal',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1F2B24),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Denní cíl',
                      style: TextStyle(fontSize: 13, color: Color(0xFF5A665E)),
                    ),
                    Text(
                      '${goalExpenditureKcal.round()} kcal',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1F2B24),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xFF5A665E)),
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
        RichText(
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
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppBottomNavigation.borderColor),
          ),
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
                    color: Color(0xFF1F2B24),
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

  OutlineInputBorder _inputBorder(Color color, {double width = 1.0}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCustomActive =
        _customFocusNode.hasFocus || _customController.text.trim().isNotEmpty;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Přidat tekutiny',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 18),

          // Tlačítka výběru množství: 100 ml, 250 ml, 500 ml
          Row(
            children: _presetsMl.map((ml) {
              final isLast = ml == _presetsMl.last;
              final isSelected = _selectedPresetMl == ml;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: isLast ? 0 : 10),
                  child: OutlinedButton(
                    key: ValueKey('water_preset_$ml'),
                    onPressed: () => _selectPreset(ml),
                    style: OutlinedButton.styleFrom(
                      backgroundColor:
                          isSelected ? AppColors.softBlue : AppColors.white,
                      foregroundColor: AppColors.darkGreen,
                      side: BorderSide(
                        color:
                            isSelected ? AppColors.waterBlue : AppColors.border,
                        width: isSelected ? 1.8 : 1.0,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      '$ml ml',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 12),

          // Pole pro vlastní množství
          TextField(
            key: const ValueKey('water_custom_amount_field'),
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
            decoration: InputDecoration(
              hintText: 'vlastní množství | 350 ml',
              hintStyle: const TextStyle(color: AppColors.hint),
              suffixText: _customController.text.isNotEmpty ? 'ml' : null,
              suffixStyle: const TextStyle(
                color: AppColors.darkGreen,
                fontWeight: FontWeight.w600,
              ),
              errorText: _errorText,
              filled: true,
              fillColor: isCustomActive ? AppColors.softBlue : AppColors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              border: _inputBorder(AppColors.border),
              enabledBorder: _inputBorder(
                isCustomActive ? AppColors.waterBlue : AppColors.border,
                width: isCustomActive ? 1.8 : 1.0,
              ),
              focusedBorder: _inputBorder(AppColors.waterBlue, width: 1.8),
              errorBorder: _inputBorder(Theme.of(context).colorScheme.error),
              focusedErrorBorder:
                  _inputBorder(AppColors.waterBlue, width: 1.8),
            ),
          ),

          const SizedBox(height: 12),

          // Tlačítka + (přidat) a - (odebrat)
          Row(
            children: [
              Expanded(
                child: _buildAdjustButton(
                  key: const ValueKey('water_add_button'),
                  icon: Icons.add,
                  tooltip: 'Přidat tekutiny',
                  onPressed: () => _submit(isAdd: true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildAdjustButton(
                  key: const ValueKey('water_remove_button'),
                  icon: Icons.remove,
                  tooltip: 'Odebrat tekutiny',
                  onPressed: () => _submit(isAdd: false),
                ),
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
    return SizedBox(
      height: 52,
      child: OutlinedButton(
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
      ),
    );
  }
}