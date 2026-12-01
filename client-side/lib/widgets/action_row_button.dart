import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'primitives/app_card.dart';

/// Reusable action row button with a circular tinted icon badge, label,
/// and trailing action icon.
///
/// Used on [TodayScreen] and [DiaryMainScreen] for quick logging actions
/// such as "Pitný režim", "Zapsat jídlo", and "Zapsat aktivity".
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
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGreen,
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

/// Compact pill-shaped quick-action button designed for multi-button rows
/// (e.g., "Voda", "Zapsat", "Vlastní" on [DiaryMainScreen]).
class AppCompactActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color borderColor;
  final Color accentColor;
  final Color textColor;
  final VoidCallback? onTap;
  final IconData trailingIcon;
  final String? trailingText;

  const AppCompactActionPill({
    super.key,
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.borderColor,
    required this.accentColor,
    this.textColor = AppColors.darkGreen,
    required this.onTap,
    this.trailingIcon = Icons.add,
    this.trailingText,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                  Icon(icon, size: 17, color: accentColor),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(width: 3),
                  if (trailingText != null)
                    Transform.translate(
                      offset: const Offset(0, -0.5),
                      child: Text(
                        trailingText!,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w500,
                          color: accentColor,
                          height: 1.0,
                        ),
                      ),
                    )
                  else
                    Icon(trailingIcon, size: 16, color: accentColor),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
