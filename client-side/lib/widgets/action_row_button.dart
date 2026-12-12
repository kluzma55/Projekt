import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'primitives/app_card.dart';

/// Reusable action row button with a circular tinted icon badge, label,
/// and trailing action icon.
///
/// Used on [TodayScreen] and [DiaryMainScreen] for quick logging actions
/// such as "Pitný režim", "Zapsat jídlo", and "Zapsat aktivitu".
class AppActionRowButton extends StatelessWidget {
  final IconData icon;
  final Color iconBgColor;
  final Color accentColor;
  final String label;
  final VoidCallback? onTap;
  final IconData trailingIcon;

  const AppActionRowButton({
    super.key,
    required this.icon,
    required this.iconBgColor,
    required this.accentColor,
    required this.label,
    required this.onTap,
    this.trailingIcon = Icons.add,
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
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: AppTextStyles.actionButtonLabel.copyWith(
                        color: AppColors.darkGreen,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.smallGap),
              Icon(trailingIcon, size: 22, color: accentColor),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact pill-shaped quick-action button designed for single or multi-button
/// action rows (e.g., "Pitný režim", "Zapsat jídlo", "Vytvořit jídlo" on
/// [DiaryMainScreen]).
///
/// Both leading [icon] and trailing [trailingIcon] / [trailingText] are optional
/// so callers can render either icon+text pills or text-only pills.
class AppCompactActionPill extends StatelessWidget {
  final IconData? icon;
  final String label;
  final Color backgroundColor;
  final Color borderColor;
  final Color? accentColor;
  final Color textColor;
  final VoidCallback? onTap;
  final IconData? trailingIcon;
  final String? trailingText;
  final double minHeight;

  const AppCompactActionPill({
    super.key,
    this.icon,
    required this.label,
    required this.backgroundColor,
    required this.borderColor,
    this.accentColor,
    this.textColor = AppColors.darkGreen,
    required this.onTap,
    this.trailingIcon,
    this.trailingText,
    this.minHeight = 38.0,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedAccent = accentColor ?? textColor;

    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(color: borderColor, width: 1.0),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 17, color: resolvedAccent),
                    const SizedBox(width: 5),
                  ],
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  if (trailingText != null) ...[
                    const SizedBox(width: 3),
                    Transform.translate(
                      offset: const Offset(0, -0.5),
                      child: Text(
                        trailingText!,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w500,
                          color: resolvedAccent,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ] else if (trailingIcon != null) ...[
                    const SizedBox(width: 3),
                    Icon(trailingIcon, size: 16, color: resolvedAccent),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
