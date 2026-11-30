import 'package:flutter/material.dart';

import '../widgets/bottom_navigation.dart';
import '../widgets/daily_progress_rings.dart';
import 'custom_activity_screen.dart';
import '../models/tables/activity_log.dart';
import '../models/tables/diary_entry.dart';
import 'food_search_screen.dart';
import 'catalog_activity_screen.dart';
import '../database/user_database.dart';
import '../widgets/saved_notification.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  final PageController _pageController = PageController();
  int _currentCardPage = 0; // 0 = Příjem, 1 = Výdej
  int _selectedNavIndex = 0; // 0 = Dnes

  // Ukázkové hodnoty (později napojíš na UserDatabase / FoodDatabase)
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

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  String _formatLiters(double value) =>
      value.toStringAsFixed(1).replaceAll('.', ',');

  void _onAddDrinkPressed() {
    final customController = TextEditingController();
    bool isPureWater = true;
    String? errorText;

    void addAmount(int ml, BuildContext sheetContext) {
      final liters = ml / 1000.0;
      setState(() {
        if (isPureWater) {
          waterLiters += liters;
        } else {
          otherDrinksLiters += liters;
        }
      });
      Navigator.pop(sheetContext);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppBottomNavigation.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.of(ctx).viewInsets.bottom,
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
                    color: Color(0xFF1F2B24),
                  ),
                ),
                const SizedBox(height: 14),

                // Přepínač: Čistá voda / Ostatní nápoje
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppBottomNavigation.lightGreen,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => isPureWater = true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: isPureWater
                                  ? Colors.white
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.water_drop,
                                  size: 16,
                                  color: isPureWater
                                      ? const Color(0xFF4B90D6)
                                      : const Color(0xFF858B80),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Čistá voda',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: isPureWater
                                        ? const Color(0xFF1F2B24)
                                        : const Color(0xFF858B80),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => isPureWater = false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: !isPureWater
                                  ? Colors.white
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.local_cafe_outlined,
                                  size: 16,
                                  color: !isPureWater
                                      ? const Color(0xFF4B90D6)
                                      : const Color(0xFF858B80),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Ostatní',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: !isPureWater
                                        ? const Color(0xFF1F2B24)
                                        : const Color(0xFF858B80),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),
                const Text(
                  'Rychlý výběr',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF5A665E),
                  ),
                ),
                const SizedBox(height: 8),

                // Tlačítka rychlého výběru: 100 ml, 250 ml, 500 ml
                Row(
                  children: [100, 250, 500].map((ml) {
                    final isLast = ml == 500;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: isLast ? 0 : 10),
                        child: OutlinedButton(
                          onPressed: () => addAmount(ml, ctx),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF1F2B24),
                            side: const BorderSide(
                              color: AppBottomNavigation.borderColor,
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

                const SizedBox(height: 18),
                const Text(
                  'Vlastní množství',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF5A665E),
                  ),
                ),
                const SizedBox(height: 8),

                // Vlastní vstup v ml + tlačítko Přidat
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: customController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          hintText: 'Např. 330',
                          hintStyle: const TextStyle(color: Color(0xFF94998F)),
                          suffixText: 'ml',
                          errorText: errorText,
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppBottomNavigation.borderColor,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppBottomNavigation.borderColor,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: Color(0xFF4B90D6),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed: () {
                          final value = int.tryParse(
                            customController.text.trim(),
                          );
                          if (value == null || value <= 0) {
                            setModalState(() {
                              errorText = 'Zadejte platné číslo';
                            });
                            return;
                          }
                          addAmount(value, ctx);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF4B90D6),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Přidat',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _onAddFoodPressed() async {
    final savedEntry = await Navigator.push<DiaryEntry>(
      context,
      MaterialPageRoute(
        builder: (context) => FoodSearchScreen(selectedDate: DateTime.now()),
      ),
    );

    if (savedEntry != null && mounted) {
      setState(() {
        eatenKcal += savedEntry.kcal;
        proteinGrams += savedEntry.proteinG;
        carbsGrams += savedEntry.carbsG;
        fatGrams += savedEntry.fatG;
        if (savedEntry.isFluidIntake) {
          otherDrinksLiters += savedEntry.amount / 1000.0;
        }
        _currentCardPage = 0;
      });

      _pageController.animateToPage(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );

      showSavedNotification(context, 'Jídlo bylo zapsáno do deníku.');
    }
  }

  Future<void> _onAddActivityPressed() async {
    bool showCatalog = true;
    final selectedDate = DateTime.now();

    Future<void> saveActivity(ActivityLog activity) async {
      await UserDatabase.instance.insertActivityLog(activity);
    }

    final result = await Navigator.push<ActivityLog>(
      context,
      MaterialPageRoute(
        builder: (context) => StatefulBuilder(
          builder: (context, setScreenState) {
            if (showCatalog) {
              return CatalogActivityScreen(
                selectedDate: selectedDate,
                onSave: saveActivity,
                onCustomActivity: () {
                  setScreenState(() => showCatalog = false);
                },
              );
            }

            return CustomActivityScreen(
              selectedDate: selectedDate,
              onSave: saveActivity,
              onCatalogActivity: () {
                setScreenState(() => showCatalog = true);
              },
            );
          },
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        activityKcal += result.burnedKcal;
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
                iconBgColor: const Color(0xFFDCEBF7),
                accentColor: const Color(0xFF4B90D6),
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
    final totalDrinks = waterLiters + otherDrinksLiters;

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
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(color: Color(0xFF1F2B24)),
                        children: [
                          TextSpan(
                            text: '${_formatLiters(totalDrinks)} ',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          TextSpan(
                            text: '/ ${_formatLiters(goalLiters)} l',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _LegendDot(
                          color: const Color(0xFF4B90D6),
                          text: 'voda ${waterLiters.round()} l',
                        ),
                        const SizedBox(width: 8),
                        _LegendDot(
                          color: const Color(0xFF7EC2F3),
                          text: 'ostatní ${_formatLiters(otherDrinksLiters)}',
                        ),
                      ],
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
