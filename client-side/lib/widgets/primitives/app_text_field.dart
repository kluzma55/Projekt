import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app_colors.dart';
import '../app_tokens.dart';

/// Accepts numeric edits as a whole, including pasted text.
class DecimalNumberInputFormatter extends TextInputFormatter {
  late final RegExp _pattern;

  DecimalNumberInputFormatter({
    int maxIntegerDigits = 5,
    int? maxFractionDigits,
    bool allowDecimalComma = false,
  }) {
    final separator = allowDecimalComma ? '[.,]' : r'\.';
    final fraction = maxFractionDigits == 0
        ? ''
        : '(?:$separator[0-9]{0,${maxFractionDigits ?? ''}})?';
    _pattern = RegExp('[0-9]{0,$maxIntegerDigits}$fraction');
  }

  bool accepts(String text) => _pattern.matchAsPrefix(text)?.end == text.length;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (accepts(newValue.text)) {
      return newValue;
    }
    return oldValue;
  }
}

/// Allows only positive integers (digits 0-9, no leading zeros) up to [maxDigits].
class PositiveIntegerInputFormatter extends TextInputFormatter {
  final int maxDigits;
  final TextInputFormatter _digitsOnly = FilteringTextInputFormatter.digitsOnly;
  final TextInputFormatter _noLeadingZeros =
      FilteringTextInputFormatter.deny(RegExp(r'^0+'));
  late final LengthLimitingTextInputFormatter _lengthLimiter;

  PositiveIntegerInputFormatter({this.maxDigits = 5}) {
    _lengthLimiter = LengthLimitingTextInputFormatter(maxDigits);
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var result = _digitsOnly.formatEditUpdate(oldValue, newValue);
    result = _noLeadingZeros.formatEditUpdate(oldValue, result);
    return _lengthLimiter.formatEditUpdate(oldValue, result);
  }
}

/// Configurable rounded input field matching the Detail jídla pill style.
///
/// Renders a [TextFormField] so it works both standalone and inside a [Form].
class AppTextField extends StatelessWidget {
  final Key? fieldKey;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool enabled;
  final String? hintText;
  final TextStyle? hintStyle;
  final String? suffixText;
  final TextStyle? suffixStyle;
  final double unitMinWidth;
  final bool numericUnitStyle;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final String? errorText;
  final TextInputType keyboardType;
  final int? maxLines;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final TextAlign textAlign;
  final List<TextInputFormatter>? inputFormatters;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final TapRegionCallback? onTapOutside;
  final ValueChanged<String>? onFieldSubmitted;
  final Color fillColor;
  final Color borderColor;
  final Color focusedBorderColor;
  final Color? focusedErrorBorderColor;
  final double borderRadius;
  final double borderWidth;
  final double focusedBorderWidth;
  final EdgeInsetsGeometry contentPadding;
  final BoxConstraints constraints;
  final TextStyle? style;
  final TextStyle? errorStyle;

  const AppTextField({
    super.key,
    this.fieldKey,
    this.controller,
    this.focusNode,
    this.enabled = true,
    this.hintText,
    this.hintStyle,
    this.suffixText,
    this.suffixStyle,
    this.unitMinWidth = 0.0,
    this.numericUnitStyle = false,
    this.prefixIcon,
    this.suffixIcon,
    this.errorText,
    this.keyboardType = TextInputType.text,
    this.maxLines = 1,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.textAlign = TextAlign.start,
    this.inputFormatters,
    this.validator,
    this.onChanged,
    this.onTap,
    this.onTapOutside,
    this.onFieldSubmitted,
    this.fillColor = AppColors.white,
    this.borderColor = AppColors.border,
    this.focusedBorderColor = AppColors.green,
    this.focusedErrorBorderColor,
    this.borderRadius = AppRadii.pill,
    this.borderWidth = 1.0,
    this.focusedBorderWidth = 1.5,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.inputHorizontal,
      vertical: AppSpacing.inputVertical,
    ),
    this.constraints = const BoxConstraints(minHeight: 48),
    this.style,
    this.errorStyle,
  });

  OutlineInputBorder _outline(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(borderRadius),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  @override
  Widget build(BuildContext context) {
    final metrics = numericUnitStyle
        ? _NumericUnitMetrics.fromConstraints(constraints)
        : null;

    final effectiveTextAlign =
        numericUnitStyle && textAlign == TextAlign.start
            ? TextAlign.right
            : textAlign;

    final effectiveStyle = numericUnitStyle
        ? (style ?? AppTextStyles.body).copyWith(fontSize: metrics!.textFontSize)
        : (style ?? AppTextStyles.body);

    final effectiveHintStyle = numericUnitStyle
        ? (hintStyle ?? AppTextStyles.hint).copyWith(
            color: AppColors.hint,
            fontStyle: FontStyle.italic,
            fontSize: metrics!.textFontSize,
          )
        : (hintStyle ?? AppTextStyles.hint);

    final effectiveSuffixIcon = suffixIcon ??
        (suffixText != null
            ? Padding(
                padding: numericUnitStyle
                    ? EdgeInsets.only(
                        left: metrics!.unitLeftGap,
                        right: metrics.unitRightPadding,
                      )
                    : const EdgeInsets.only(left: 6, right: 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: unitMinWidth),
                  child: Text(
                    suffixText!,
                    textAlign:
                        numericUnitStyle ? TextAlign.right : TextAlign.start,
                    style: suffixStyle ??
                        TextStyle(
                          fontSize:
                              numericUnitStyle ? metrics!.unitFontSize : 16,
                          color: AppColors.darkGreen,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ),
              )
            : null);

    return TextFormField(
      key: fieldKey,
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      cursorColor: focusedBorderColor,
      keyboardType: keyboardType,
      maxLines: maxLines,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      textAlign: effectiveTextAlign,
      inputFormatters: inputFormatters,
      validator: validator,
      onChanged: onChanged,
      onTap: onTap,
      onTapOutside: onTapOutside,
      onFieldSubmitted: onFieldSubmitted,
      style: effectiveStyle,
      decoration: InputDecoration(
        isDense: true,
        constraints: constraints,
        filled: true,
        fillColor: fillColor,
        hintText: hintText,
        hintStyle: effectiveHintStyle,
        prefixIcon: prefixIcon,
        suffixIcon: effectiveSuffixIcon,
        suffixIconConstraints: const BoxConstraints(
          minWidth: 0,
          minHeight: 0,
        ),
        errorText: errorText,
        errorStyle: errorStyle,
        contentPadding: contentPadding,
        border: _outline(borderColor, borderWidth),
        enabledBorder: _outline(borderColor, borderWidth),
        focusedBorder: _outline(focusedBorderColor, focusedBorderWidth),
        errorBorder: _outline(Theme.of(context).colorScheme.error, borderWidth),
        focusedErrorBorder: _outline(
          focusedErrorBorderColor ?? focusedBorderColor,
          focusedBorderWidth,
        ),
      ),
    );
  }
}

class _NumericUnitMetrics {
  final double textFontSize;
  final double unitFontSize;
  final double unitLeftGap;
  final double unitRightPadding;

  const _NumericUnitMetrics({
    required this.textFontSize,
    required this.unitFontSize,
    required this.unitLeftGap,
    required this.unitRightPadding,
  });

  /// Computes text, unit, and padding sizes scaled relative to the input box's
  /// height, anchored at the 34dp macro nutrient input box in CustomFoodScreen.
  factory _NumericUnitMetrics.fromConstraints(BoxConstraints constraints) {
    final boxHeight =
        constraints.minHeight.isFinite && constraints.minHeight > 0
            ? constraints.minHeight
            : 48.0;

    final double textSize;
    final double unitSize;
    final double rightPadding;

    if (boxHeight < 34.0) {
      textSize = (16.0 - (34.0 - boxHeight) * 0.5).clamp(12.5, 16.0);
      unitSize = (13.0 * (boxHeight / 34.0)).clamp(11.0, 13.0);
      rightPadding = (12.0 - (34.0 - boxHeight) * 0.5).clamp(8.0, 12.0);
    } else {
      textSize = boxHeight > 48.0
          ? (16.0 + (boxHeight - 48.0) * 0.15).clamp(16.0, 20.0)
          : 16.0;
      unitSize = (13.0 + (boxHeight - 34.0) / 14.0).clamp(13.0, 15.5);
      rightPadding = (12.0 + (boxHeight - 34.0) / 7.0).clamp(12.0, 16.0);
    }

    final leftGap = boxHeight >= 40.0 ? 6.0 : 4.0;
    return _NumericUnitMetrics(
      textFontSize: textSize,
      unitFontSize: unitSize,
      unitLeftGap: leftGap,
      unitRightPadding: rightPadding,
    );
  }
}
