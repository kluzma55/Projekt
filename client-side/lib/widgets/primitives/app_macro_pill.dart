import 'dart:math' as math;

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

/// Single colored segment for [MacroRatioBar].
class MacroBarSegment {
  final double value;
  final Color color;

  const MacroBarSegment({
    required this.value,
    required this.color,
  });
}

/// Horizontal multi-segment progress/ratio bar displaying proportional
/// rounded pills separated by [gap], or an empty neutral track when all
/// segment values are zero.
class MacroRatioBar extends StatelessWidget {
  final List<MacroBarSegment> segments;
  final double height;
  final double gap;
  final double minSegmentWidth;
  final Color emptyTrackColor;

  const MacroRatioBar({
    super.key,
    required this.segments,
    this.height = 9.0,
    this.gap = 3.0,
    this.minSegmentWidth = 8.0,
    this.emptyTrackColor = AppColors.progressTrack,
  });

  @override
  Widget build(BuildContext context) {
    final active = segments
        .where((segment) => segment.value.isFinite && segment.value > 0)
        .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final radius = BorderRadius.circular(height / 2);

        if (active.isEmpty || totalWidth <= 0) {
          return Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              color: emptyTrackColor,
              borderRadius: radius,
            ),
          );
        }

        final widths = _computeSegmentWidths(active, totalWidth);
        return SizedBox(
          height: height,
          width: totalWidth,
          child: Row(
            children: [
              for (int i = 0; i < active.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                Container(
                  width: widths[i],
                  height: height,
                  decoration: BoxDecoration(
                    color: active[i].color,
                    borderRadius: radius,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  List<double> _computeSegmentWidths(
    List<MacroBarSegment> active,
    double totalWidth,
  ) {
    final totalGaps = gap * math.max(0, active.length - 1);
    final usableWidth = math.max(0.0, totalWidth - totalGaps);
    if (usableWidth <= 0) {
      return List<double>.filled(active.length, 0.0);
    }

    final totalValue = active.fold<double>(0.0, (sum, s) => sum + s.value);
    final effectiveMin = math.min(minSegmentWidth, usableWidth / active.length);

    final rawWidths = [
      for (final s in active) usableWidth * (s.value / totalValue),
    ];

    // Reserve minimum visible width for tiny non-zero segments, taking excess
    // proportionally from segments larger than effectiveMin.
    double deficit = 0.0;
    double surplusTotal = 0.0;
    for (final w in rawWidths) {
      if (w < effectiveMin) {
        deficit += effectiveMin - w;
      } else {
        surplusTotal += w - effectiveMin;
      }
    }

    if (deficit <= 0 || surplusTotal <= 0) {
      return rawWidths;
    }

    final shrinkRatio = ((surplusTotal - deficit) / surplusTotal).clamp(0.0, 1.0);
    return [
      for (final w in rawWidths)
        w < effectiveMin
            ? effectiveMin
            : effectiveMin + (w - effectiveMin) * shrinkRatio,
    ];
  }
}
