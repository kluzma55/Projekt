import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../app_tokens.dart';

/// Standard bordered surface card used for form sections and detail blocks.
class AppCard extends StatelessWidget {
  final Widget child;
  final Color backgroundColor;
  final Color borderColor;
  final double borderRadius;
  final double borderWidth;
  final EdgeInsetsGeometry padding;

  const AppCard({
    super.key,
    required this.child,
    this.backgroundColor = AppColors.cardBg,
    this.borderColor = AppColors.border,
    this.borderRadius = AppRadii.card,
    this.borderWidth = 1.0,
    this.padding = const EdgeInsets.all(AppSpacing.cardPadding),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: child,
    );
  }
}

/// Soft-tinted banner container for summary headers and informational notices.
class AppTintedBanner extends StatelessWidget {
  final Widget child;
  final Color backgroundColor;
  final Color? borderColor;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  const AppTintedBanner({
    super.key,
    required this.child,
    this.backgroundColor = AppColors.foodCardBg,
    this.borderColor,
    this.borderRadius = AppRadii.banner,
    this.padding = const EdgeInsets.symmetric(
      horizontal: 18,
      vertical: AppSpacing.cardPadding,
    ),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: child,
    );
  }
}
