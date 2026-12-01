import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'primitives/app_bottom_sheet.dart';
import 'primitives/app_equal_row.dart';
import 'primitives/app_selectable_button.dart';
import 'primitives/app_text_field.dart';

/// Selected fluid adjustment returned by [showDrinkIntakeBottomSheet].
class DrinkAdjustment {
  final int ml;
  final bool isAdd;

  const DrinkAdjustment({
    required this.ml,
    required this.isAdd,
  });
}

/// Opens the reusable pure-water intake modal bottom sheet.
Future<DrinkAdjustment?> showDrinkIntakeBottomSheet(BuildContext context) {
  return showAppBottomSheet<DrinkAdjustment>(
    context: context,
    builder: (_) => const DrinkIntakeBottomSheet(),
  );
}

/// Modal bottom sheet allowing the user to add or subtract pure water
/// via preset buttons (100/250/500 ml) or a custom integer amount.
class DrinkIntakeBottomSheet extends StatefulWidget {
  const DrinkIntakeBottomSheet({super.key});

  @override
  State<DrinkIntakeBottomSheet> createState() => _DrinkIntakeBottomSheetState();
}

class _DrinkIntakeBottomSheetState extends State<DrinkIntakeBottomSheet> {
  static const List<int> _presetsMl = [100, 250, 500];
  static const int _maxEntryMl = 20000;
  static const int _maxInputDigits = 5;

  final TextEditingController _customController = TextEditingController();
  final FocusNode _customFocusNode = FocusNode();

  int? _selectedPresetMl;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _customFocusNode.addListener(_onCustomFocusChanged);
  }

  @override
  void dispose() {
    _customFocusNode.removeListener(_onCustomFocusChanged);
    _customFocusNode.dispose();
    _customController.dispose();
    super.dispose();
  }

  void _onCustomFocusChanged() {
    setState(() {
      if (_customFocusNode.hasFocus) {
        _selectedPresetMl = null;
        _errorText = null;
      }
    });
  }

  void _selectPreset(int ml) {
    _customFocusNode.unfocus();
    _customController.clear();
    setState(() {
      _selectedPresetMl = ml;
      _errorText = null;
    });
  }

  void _submit({required bool isAdd}) {
    final trimmed = _customController.text.trim();
    final int? amountMl = _selectedPresetMl ?? int.tryParse(trimmed);

    if (amountMl == null || amountMl <= 0) {
      setState(() {
        _errorText = _selectedPresetMl == null && trimmed.isEmpty
            ? 'Vyberte nebo zadejte množství v ml'
            : 'Zadejte platné číslo';
      });
      return;
    }

    if (isAdd && amountMl > _maxEntryMl) {
      setState(() {
        _errorText = 'Maximální množství je $_maxEntryMl ml';
      });
      return;
    }

    Navigator.pop(
      context,
      DrinkAdjustment(
        ml: amountMl,
        isAdd: isAdd,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCustomActive =
        _customFocusNode.hasFocus || _customController.text.trim().isNotEmpty;

    return AppBottomSheet(
      title: 'Přidat tekutiny',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Preset selection buttons: 100 ml, 250 ml, 500 ml.
          AppEqualRow(
            gap: 10,
            children: [
              for (final ml in _presetsMl)
                AppSelectableButton(
                  key: ValueKey('water_preset_$ml'),
                  selected: _selectedPresetMl == ml,
                  onPressed: () => _selectPreset(ml),
                  selectedBackgroundColor: AppColors.softBlue,
                  selectedBorderColor: AppColors.waterBlue,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$ml ml',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: AppSpacing.itemGap),

          // Custom amount input field.
          AppTextField(
            fieldKey: const ValueKey('water_custom_amount_field'),
            controller: _customController,
            focusNode: _customFocusNode,
            keyboardType: TextInputType.number,
            inputFormatters: [
              PositiveIntegerInputFormatter(maxDigits: _maxInputDigits),
            ],
            style: const TextStyle(
              color: AppColors.darkGreen,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            onTap: () {
              setState(() {
                _selectedPresetMl = null;
                _errorText = null;
              });
            },
            onChanged: (_) {
              setState(() {
                _selectedPresetMl = null;
                _errorText = null;
              });
            },
            hintText: 'vlastní množství | 350 ml',
            suffixText: _customController.text.isNotEmpty ? 'ml' : null,
            suffixStyle: const TextStyle(
              color: AppColors.darkGreen,
              fontWeight: FontWeight.w600,
            ),
            errorText: _errorText,
            fillColor: isCustomActive ? AppColors.softBlue : AppColors.white,
            borderColor:
                isCustomActive ? AppColors.waterBlue : AppColors.border,
            focusedBorderColor: AppColors.waterBlue,
            borderRadius: AppRadii.chip,
            borderWidth: isCustomActive ? 1.8 : 1.0,
            focusedBorderWidth: 1.8,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
          ),

          const SizedBox(height: AppSpacing.itemGap),

          // Add (+) and remove (-) action buttons.
          AppEqualRow(
            gap: AppSpacing.itemGap,
            itemHeight: 52,
            children: [
              _buildAdjustButton(
                key: const ValueKey('water_add_button'),
                icon: Icons.add,
                tooltip: 'Přidat tekutiny',
                onPressed: () => _submit(isAdd: true),
              ),
              _buildAdjustButton(
                key: const ValueKey('water_remove_button'),
                icon: Icons.remove,
                tooltip: 'Odebrat tekutiny',
                onPressed: () => _submit(isAdd: false),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAdjustButton({
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton(
      key: key,
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.waterBlue,
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      child: Icon(
        icon,
        size: 28,
        color: AppColors.waterBlue,
        semanticLabel: tooltip,
      ),
    );
  }
}
