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
    final effectiveSuffixIcon = suffixIcon ??
        (suffixText != null
            ? Padding(
                padding: const EdgeInsets.only(left: 6, right: 16),
                child: Text(
                  suffixText!,
                  style: suffixStyle ??
                      const TextStyle(
                        fontSize: 16,
                        color: AppColors.darkGreen,
                        fontWeight: FontWeight.w500,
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
      textAlign: textAlign,
      inputFormatters: inputFormatters,
      validator: validator,
      onChanged: onChanged,
      onTap: onTap,
      onTapOutside: onTapOutside,
      onFieldSubmitted: onFieldSubmitted,
      style: style ?? AppTextStyles.body,
      decoration: InputDecoration(
        isDense: true,
        constraints: constraints,
        filled: true,
        fillColor: fillColor,
        hintText: hintText,
        hintStyle: hintStyle ?? AppTextStyles.hint,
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
