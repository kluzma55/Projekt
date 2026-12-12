import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'primitives/app_card.dart';
import 'primitives/app_controls.dart';
import 'primitives/app_macro_pill.dart';

/// Displays live-calculated calories, daily goal percentage, remaining daily
/// calories, proportional macro ratio bar, macro breakdown, and expandable
/// detailed nutrition rows for a food entry.
class FoodNutritionOverviewCard extends StatelessWidget {
  final int amount;
  final String unit;
  final double? kcal;
  final double? proteinG;
  final double? carbsG;
  final double? sugarsG;
  final double? fatG;
  final double? saturatedFatG;
  final double? fibersG;
  final double? saltG;
  final double dailyGoalKcal;
  final double otherEatenKcal;
  final bool showDetails;
  final VoidCallback onToggleDetails;

  const FoodNutritionOverviewCard({
    super.key,
    required this.amount,
    required this.unit,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.sugarsG,
    required this.fatG,
    required this.saturatedFatG,
    required this.fibersG,
    required this.saltG,
    required this.dailyGoalKcal,
    required this.otherEatenKcal,
    required this.showDetails,
    required this.onToggleDetails,
  });

  /// Formats a numeric value using Czech decimal comma, trimming trailing zeros.
  static String formatNumber(double? value, {int decimals = 1}) {
    if (value == null) return '-';
    final fixed = value.toStringAsFixed(decimals);
    var trimmed = fixed.contains('.')
        ? fixed.replaceFirst(RegExp(r'\.?0+$'), '')
        : fixed;
    if (trimmed == '-0') trimmed = '0';
    return trimmed.replaceAll('.', ',');
  }

  /// Formats an integer with Czech thousands separator (regular space).
  static String formatGroupedInt(int value) {
    final negative = value < 0;
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write(' ');
      }
      buffer.write(digits[i]);
    }
    return negative ? '-$buffer' : buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final displayedKcal = (kcal ?? 0.0).round();
    final goalPercent =
        dailyGoalKcal > 0 ? (displayedKcal / dailyGoalKcal * 100).round() : 0;
    final remainingKcal =
        (dailyGoalKcal - otherEatenKcal - displayedKcal).round();
    final remainingText = remainingKcal >= 0
        ? 'zbývá ${formatGroupedInt(remainingKcal)} kcal'
        : 'přes cíl ${formatGroupedInt(-remainingKcal)} kcal';
    final remainingColor =
        remainingKcal >= 0 ? AppColors.green : AppColors.activityRed;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Na ${formatGroupedInt(amount)} $unit',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.summaryMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: RichText(
                        maxLines: 1,
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: formatNumber(kcal, decimals: 0),
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: AppColors.green,
                                height: 1.05,
                              ),
                            ),
                            const TextSpan(
                              text: ' kcal',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.green,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.itemGap),
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        '$goalPercent % denního cíle',
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.summaryMuted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        remainingText,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: remainingColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!showDetails) ...[
            const SizedBox(height: 12),
            MacroRatioBar(
              segments: [
                MacroBarSegment(
                  value: proteinG ?? 0,
                  color: AppColors.macroProteinOver,
                ),
                MacroBarSegment(
                  value: carbsG ?? 0,
                  color: AppColors.macroCarbsOver,
                ),
                MacroBarSegment(
                  value: fatG ?? 0,
                  color: AppColors.macroFat,
                ),
              ],
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                children: [
                  _macroColumn(
                    'Bílkoviny',
                    proteinG,
                    labelColor: AppColors.macroProteinOver,
                  ),
                  const VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: AppColors.border,
                    indent: 4,
                    endIndent: 4,
                  ),
                  _macroColumn(
                    'Sacharidy',
                    carbsG,
                    labelColor: AppColors.macroCarbsOver,
                  ),
                  const VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: AppColors.border,
                    indent: 4,
                    endIndent: 4,
                  ),
                  _macroColumn(
                    'Tuky',
                    fatG,
                    labelColor: AppColors.macroFatOver,
                  ),
                ],
              ),
            ),
          ] else ...[
            const Divider(color: AppColors.border, height: 20),
            FoodNutritionDetailsSection(
              proteinG: proteinG,
              carbsG: carbsG,
              sugarsG: sugarsG,
              fatG: fatG,
              saturatedFatG: saturatedFatG,
              fibersG: fibersG,
              saltG: saltG,
            ),
          ],
          const SizedBox(height: 14),
          Material(
            color: AppColors.foodCardBg,
            borderRadius: BorderRadius.circular(AppRadii.button),
            child: InkWell(
              onTap: onToggleDetails,
              borderRadius: BorderRadius.circular(AppRadii.button),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        showDetails
                            ? 'Skrýt podrobnosti'
                            : 'Zobrazit podrobnosti',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkGreen,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      showDetails
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      color: AppColors.green,
                      size: 22,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _macroColumn(String label, double? value, {Color? labelColor}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      labelColor != null ? FontWeight.w600 : FontWeight.w400,
                  color: labelColor ?? AppColors.muted,
                ),
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${formatNumber(value)} g',
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.summaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared list of detailed macro, sugar, saturated fat, fiber, and salt rows.
class FoodNutritionDetailsSection extends StatelessWidget {
  final double? kcal;
  final double? proteinG;
  final double? carbsG;
  final double? sugarsG;
  final double? fatG;
  final double? saturatedFatG;
  final double? fibersG;
  final double? saltG;

  const FoodNutritionDetailsSection({
    super.key,
    this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.sugarsG,
    required this.fatG,
    required this.saturatedFatG,
    required this.fibersG,
    required this.saltG,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (kcal != null) ...[
          AppKeyValueRow(
            label: 'Energie',
            value:
                '${FoodNutritionOverviewCard.formatNumber(kcal, decimals: 0)} kcal',
            labelStyle: const TextStyle(
              fontSize: 15,
              color: AppColors.green,
              fontWeight: FontWeight.w600,
            ),
            valueStyle: const TextStyle(
              fontSize: 15,
              color: AppColors.green,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Divider(color: AppColors.border, height: 14),
        ],
        _detailRow(
          'Bílkoviny',
          proteinG,
          labelColor: AppColors.macroProteinOver,
        ),
        const Divider(color: AppColors.border, height: 14),
        _detailRow(
          'Sacharidy',
          carbsG,
          labelColor: AppColors.macroCarbsOver,
        ),
        const SizedBox(height: 4),
        _detailRow('z toho cukry', sugarsG, indented: true),
        const Divider(color: AppColors.border, height: 14),
        _detailRow(
          'Tuky',
          fatG,
          labelColor: AppColors.macroFatOver,
        ),
        const SizedBox(height: 4),
        _detailRow(
          'z toho nasycené mastné kyseliny',
          saturatedFatG,
          indented: true,
        ),
        const Divider(color: AppColors.border, height: 14),
        _detailRow('Vláknina', fibersG),
        const Divider(color: AppColors.border, height: 14),
        _detailRow('Sůl', saltG, decimals: 2),
      ],
    );
  }

  Widget _detailRow(
    String label,
    double? value, {
    bool indented = false,
    int decimals = 1,
    Color? labelColor,
  }) {
    final text = value == null
        ? '- g'
        : '${FoodNutritionOverviewCard.formatNumber(value, decimals: decimals)} g';
    return AppKeyValueRow(
      label: label,
      value: text,
      indented: indented,
      labelStyle: labelColor != null
          ? TextStyle(
              fontSize: 15,
              color: labelColor,
              fontWeight: FontWeight.w600,
            )
          : null,
    );
  }
}

/// Shows a modal dialog displaying nutritional values per 100 g/ml for a food
/// or recipe ingredient.
Future<void> showFoodPer100NutritionDialog(
  BuildContext context, {
  required String name,
  required String unit,
  required double kcalPer100,
  required double proteinPer100,
  required double carbsPer100,
  double? sugarsPer100,
  required double fatPer100,
  double? saturatedFatPer100,
  double? fibersPer100,
  double? saltPer100,
}) {
  final normalizedUnit = unit.trim().toLowerCase() == 'ml' ? 'ml' : 'g';
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (dialogContext) => Dialog(
      key: const Key('ingredient_nutrition_dialog'),
      backgroundColor: AppColors.background,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.dialog),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.cardTitle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.smallGap),
                  IconButton.filled(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    tooltip: 'Zavřít',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.lightGreen,
                      foregroundColor: AppColors.green,
                    ),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Výživové hodnoty na 100 $normalizedUnit',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.summaryMuted,
                ),
              ),
              const SizedBox(height: 10),
              MacroRatioBar(
                segments: [
                  MacroBarSegment(
                    value: proteinPer100,
                    color: AppColors.macroProteinOver,
                  ),
                  MacroBarSegment(
                    value: carbsPer100,
                    color: AppColors.macroCarbsOver,
                  ),
                  MacroBarSegment(
                    value: fatPer100,
                    color: AppColors.macroFat,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: FoodNutritionDetailsSection(
                  kcal: kcalPer100,
                  proteinG: proteinPer100,
                  carbsG: carbsPer100,
                  sugarsG: sugarsPer100,
                  fatG: fatPer100,
                  saturatedFatG: saturatedFatPer100,
                  fibersG: fibersPer100,
                  saltG: saltPer100,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Prompts the user when a saved food or recipe source has been modified or
/// deleted after being added to a recipe ingredient list or diary entry.
/// Returns `true` if `Aktualizovat` is pressed, `false` on `Ponechat`/`Zavřít`.
Future<bool?> showFoodSourceChangedDialog(
  BuildContext context, {
  required String storedName,
  required String storedUnit,
  required double storedKcalPer100,
  String? currentName,
  String? currentUnit,
  double? currentKcalPer100,
  bool isMissing = false,
  bool isMeal = false,
  required String addedInLabel,
  required String storedInLabel,
}) {
  final normalizedStoredUnit =
      storedUnit.trim().toLowerCase() == 'ml' ? 'ml' : 'g';
  final normalizedCurrentUnit =
      (currentUnit ?? storedUnit).trim().toLowerCase() == 'ml' ? 'ml' : 'g';
  final missing =
      isMissing || currentName == null || currentKcalPer100 == null;
  final storedText = FoodNutritionOverviewCard.formatNumber(
    storedKcalPer100,
    decimals: 1,
  );
  final currentText = currentKcalPer100 != null
      ? FoodNutritionOverviewCard.formatNumber(currentKcalPer100, decimals: 1)
      : '';

  final titleText = missing
      ? (isMeal ? 'Smazaný recept' : 'Smazaná potravina')
      : (isMeal ? 'Změněný recept' : 'Změněná potravina');

  final bodyText = missing
      ? (isMeal
            ? 'Recept „$storedName“ byl od přidání $addedInLabel '
                'smazán nebo deaktivován. $storedInLabel '
                'zůstávají uložené původní hodnoty.'
            : 'Potravina „$storedName“ byla od přidání $addedInLabel '
                'smazána nebo deaktivována. $storedInLabel '
                'zůstávají uložené původní hodnoty.')
      : (isMeal
            ? 'Recept „$storedName“ byl od přidání $addedInLabel '
                'upraven.\n\n'
                '$storedInLabel: $storedText kcal / 100 $normalizedStoredUnit\n'
                'Aktuálně ($currentName): $currentText kcal / '
                '100 $normalizedCurrentUnit'
            : 'Potravina „$storedName“ byla od přidání $addedInLabel '
                'upravena.\n\n'
                '$storedInLabel: $storedText kcal / 100 $normalizedStoredUnit\n'
                'Aktuálně ($currentName): $currentText kcal / '
                '100 $normalizedCurrentUnit');

  return showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (dialogContext) => Dialog(
      backgroundColor: AppColors.background,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.dialog),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                      color: AppColors.deleteSoftRed,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.error_outline,
                      size: 18,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.itemGap),
                  Expanded(
                    child: Text(
                      titleText,
                      style: AppTextStyles.cardTitle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.itemGap),
              Text(
                bodyText,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.darkGreen,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              if (missing)
                ElevatedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: AppColors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.button),
                    ),
                  ),
                  child: const Text('Zavřít'),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () =>
                            Navigator.of(dialogContext).pop(false),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.darkGreen,
                          minimumSize: const Size.fromHeight(44),
                        ),
                        child: const Text('Ponechat'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.smallGap),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () =>
                            Navigator.of(dialogContext).pop(true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.green,
                          foregroundColor: AppColors.white,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppRadii.button),
                          ),
                        ),
                        child: const Text('Aktualizovat'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
