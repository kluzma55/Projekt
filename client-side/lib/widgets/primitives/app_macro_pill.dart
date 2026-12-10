import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../app_tokens.dart';

/// Compact tinted badge displaying a macronutrient label and formatted amount
/// (e.g., `B 69 g` or `Bílkoviny 90 g`).
class AppMacroPill extends StatelessWidget {
  final String label;
  final String value;
  final Color accentColor;
  final Color textColor;
  final double backgroundAlpha;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final double borderRadius;

  const AppMacroPill({
    super.key,
    required this.label,
    required this.value,
    required this.accentColor,
    required this.textColor,
    this.backgroundAlpha = 0.14,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    this.fontSize = 12,
    this.borderRadius = AppRadii.pill,
  });

  /// Protein pill using [AppColors.macroProtein] / [AppColors.macroProteinOver].
  const AppMacroPill.protein({
    super.key,
    this.label = 'B',
    required this.value,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    this.fontSize = 11,
    this.backgroundAlpha = 0.09,
  })  : accentColor = AppColors.macroProtein,
        textColor = AppColors.macroProteinOver,
        borderRadius = AppRadii.pill;

  /// Carbohydrate pill using [AppColors.macroCarbs] / [AppColors.macroCarbsOver].
  const AppMacroPill.carbs({
    super.key,
    this.label = 'S',
    required this.value,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    this.fontSize = 11,
    this.backgroundAlpha = 0.09,
  })  : accentColor = AppColors.macroCarbs,
        textColor = AppColors.macroCarbsOver,
        borderRadius = AppRadii.pill;

  /// Fat pill using [AppColors.macroFat] / [AppColors.macroFatOver].
  const AppMacroPill.fat({
    super.key,
    this.label = 'T',
    required this.value,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    this.fontSize = 11,
    this.backgroundAlpha = 0.10,
  })  : accentColor = AppColors.macroFat,
        textColor = AppColors.macroFatOver,
        borderRadius = AppRadii.pill;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: backgroundAlpha),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: RichText(
        maxLines: 1,
        text: TextSpan(
          style: TextStyle(fontSize: fontSize, color: textColor),
          children: [
            TextSpan(
              text: '$label ',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact pill-shaped `na 100 g` / `na 100 ml` unit switcher.
class AppUnitPillSwitch extends StatelessWidget {
  final String unit; // 'g' or 'ml'
  final ValueChanged<String>? onChanged;
  final bool enabled;

  const AppUnitPillSwitch({
    super.key,
    required this.unit,
    this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final options = const ['g', 'ml'];
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: AppColors.lightGreen,
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: IntrinsicWidth(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final option in options)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    onTap: !enabled || unit == option || onChanged == null
                        ? null
                        : () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            onChanged!(option);
                          },
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: unit == option
                            ? AppColors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                      child: Text(
                        'na 100 $option',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13,
                          color: unit == option
                              ? AppColors.green
                              : AppColors.muted,
                          fontWeight: unit == option
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
