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
