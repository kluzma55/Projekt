import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../app_tokens.dart';

/// Outlined button with distinct idle and active ("pressed in") colors.
///
/// Both the fill ([backgroundColor] / [selectedBackgroundColor]) and outline
/// ([borderColor] / [selectedBorderColor]) are configurable so it can be reused
/// across hydration, nutrition, and filter groups.
class AppSelectableButton extends StatelessWidget {
  final Widget child;
  final bool selected;
  final VoidCallback? onPressed;
  final Color backgroundColor;
  final Color selectedBackgroundColor;
  final Color borderColor;
  final Color selectedBorderColor;
  final Color foregroundColor;
  final Color selectedForegroundColor;
  final double borderRadius;
  final double borderWidth;
  final double selectedBorderWidth;
  final EdgeInsetsGeometry padding;

  const AppSelectableButton({
    super.key,
    required this.child,
    required this.selected,
    required this.onPressed,
    this.backgroundColor = AppColors.white,
    this.selectedBackgroundColor = AppColors.softBlue,
    this.borderColor = AppColors.border,
    this.selectedBorderColor = AppColors.waterBlue,
    this.foregroundColor = AppColors.darkGreen,
    this.selectedForegroundColor = AppColors.darkGreen,
    this.borderRadius = AppRadii.chip,
    this.borderWidth = 1.0,
    this.selectedBorderWidth = 1.8,
    this.padding = const EdgeInsets.symmetric(vertical: 14),
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: selected ? selectedBackgroundColor : backgroundColor,
        foregroundColor: selected ? selectedForegroundColor : foregroundColor,
        side: BorderSide(
          color: selected ? selectedBorderColor : borderColor,
          width: selected ? selectedBorderWidth : borderWidth,
        ),
        padding: padding,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      ),
      child: child,
    );
  }
}
