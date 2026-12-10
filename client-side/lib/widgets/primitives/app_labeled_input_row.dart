import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app_colors.dart';
import 'app_text_field.dart';
import '../app_tokens.dart';

/// Responsive row pairing a left label (and optional [subtitle]) with an
/// inline numeric [AppTextField] on the right.
///
/// Uses flexible sizing constrained by [minFieldWidth]..[maxFieldWidth]
/// instead of a fixed pixel width so labels remain legible across narrow
/// screens and large system font scales.
class AppLabeledInputRow extends StatelessWidget {
  final Key? fieldKey;
  final String label;
  final String? subtitle;
  final TextStyle? labelStyle;
  final double labelLeftPadding;
  final String hintText;
  final String unit;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final bool enabled;
  final bool integerOnly;
  final double minFieldWidth;
  final double maxFieldWidth;
  final double borderRadius;
  final BoxConstraints fieldConstraints;
  final EdgeInsetsGeometry fieldContentPadding;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter>? inputFormatters;

  const AppLabeledInputRow({
    super.key,
    this.fieldKey,
    required this.label,
    this.subtitle,
    this.labelStyle,
    this.labelLeftPadding = 0.0,
    required this.hintText,
    required this.unit,
    required this.controller,
    this.focusNode,
    this.textInputAction,
    this.onFieldSubmitted,
    this.enabled = true,
    this.integerOnly = false,
    this.minFieldWidth = 104.0,
    this.maxFieldWidth = 152.0,
    this.borderRadius = AppRadii.chip,
    this.fieldConstraints = const BoxConstraints(minHeight: 48),
    this.fieldContentPadding = const EdgeInsets.symmetric(
      horizontal: 10,
      vertical: AppSpacing.inputVertical,
    ),
    this.validator,
    this.onChanged,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 3,
          child: Padding(
            padding: EdgeInsets.only(left: labelLeftPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: labelStyle ?? AppTextStyles.body),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.hint,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.itemGap),
        Flexible(
          flex: 2,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: minFieldWidth,
              maxWidth: maxFieldWidth,
            ),
            child: AppTextField(
              fieldKey: fieldKey,
              controller: controller,
              focusNode: focusNode,
              textInputAction: textInputAction,
              onFieldSubmitted: onFieldSubmitted,
              enabled: enabled,
              onChanged: onChanged,
              keyboardType: integerOnly
                  ? TextInputType.number
                  : const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: false,
                    ),
              inputFormatters: inputFormatters,
              textAlign: TextAlign.right,
              hintText: hintText,
              hintStyle: const TextStyle(
                color: AppColors.hint,
                fontStyle: FontStyle.italic,
              ),
              suffixIcon: Padding(
                padding: const EdgeInsets.only(left: 4, right: 12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 32),
                  child: Text(
                    unit,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              borderRadius: borderRadius,
              constraints: fieldConstraints,
              contentPadding: fieldContentPadding,
              errorStyle: const TextStyle(fontSize: 11),
              validator: validator,
            ),
          ),
        ),
      ],
    );
  }
}
