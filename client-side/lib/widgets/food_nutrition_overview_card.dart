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
    final trimmed = fixed.contains('.')
        ? fixed.replaceFirst(RegExp(r'\.?0+$'), '')
        : fixed;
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

  Widget _detailRow(
    String label,
    double? value, {
    bool indented = false,
    int decimals = 1,
    Color? labelColor,
  }) {
    final text =
        value == null ? '- g' : '${formatNumber(value, decimals: decimals)} g';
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
