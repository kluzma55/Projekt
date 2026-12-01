import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../app_tokens.dart';

/// Pill-shaped dropdown/picker trigger row (e.g., "Zařadit do: Snídaně").
class AppSelectorRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool enabled;
  final Color backgroundColor;
  final Color borderColor;
  final Color iconColor;
  final double borderRadius;
  final double minHeight;

  const AppSelectorRow({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.enabled = true,
    this.backgroundColor = AppColors.white,
    this.borderColor = AppColors.border,
    this.iconColor = AppColors.green,
    this.borderRadius = AppRadii.pill,
    this.minHeight = 48.0,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled
          ? () {
              FocusManager.instance.primaryFocus?.unfocus();
              onTap?.call();
            }
          : null,
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(borderRadius),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkGreen,
                        ),
                      ),
                      Text(
                        value,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: AppColors.darkGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.smallGap),
            Container(
              width: 1,
              height: 20,
              color: borderColor,
            ),
            const SizedBox(width: AppSpacing.smallGap),
            Icon(
              Icons.keyboard_arrow_down,
              color: iconColor,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

/// Pill-shaped toggle checkbox tile (e.g., "Započítat do tekutin").
class AppCheckTile extends StatelessWidget {
  final String label;
  final bool checked;
  final VoidCallback? onTap;
  final bool enabled;
  final Color backgroundColor;
  final Color activeColor;
  final double borderRadius;
  final double minHeight;

  const AppCheckTile({
    super.key,
    required this.label,
    required this.checked,
    this.onTap,
    this.enabled = true,
    this.backgroundColor = AppColors.lightGreen,
    this.activeColor = AppColors.green,
    this.borderRadius = AppRadii.pill,
    this.minHeight = 48.0,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled
          ? () {
              FocusManager.instance.primaryFocus?.unfocus();
              onTap?.call();
            }
          : null,
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: checked ? activeColor : AppColors.white,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: checked ? activeColor : AppColors.border,
                ),
              ),
              child: checked
                  ? const Icon(Icons.check, size: 17, color: AppColors.white)
                  : null,
            ),
            const SizedBox(width: AppSpacing.itemGap),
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
          ],
        ),
      ),
    );
  }
}

/// Label + value summary row with optional left indentation and custom styles.
class AppKeyValueRow extends StatelessWidget {
  final String label;
  final String value;
  final bool indented;
  final TextStyle? labelStyle;
  final TextStyle? valueStyle;
  final EdgeInsetsGeometry? padding;

  const AppKeyValueRow({
    super.key,
    required this.label,
    required this.value,
    this.indented = false,
    this.labelStyle,
    this.valueStyle,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ??
          EdgeInsets.only(
            left: indented ? 14 : 0,
            top: 2,
            bottom: 2,
          ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: labelStyle ??
                  TextStyle(
                    fontSize: indented ? 14 : 15,
                    color: indented ? AppColors.muted : AppColors.darkGreen,
                    fontWeight: indented ? FontWeight.w400 : FontWeight.w500,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.smallGap),
          Text(
            value,
            textAlign: TextAlign.end,
            style: valueStyle ??
                TextStyle(
                  fontSize: indented ? 14 : 15,
                  color: AppColors.darkGreen,
                  fontWeight: indented ? FontWeight.w400 : FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}
