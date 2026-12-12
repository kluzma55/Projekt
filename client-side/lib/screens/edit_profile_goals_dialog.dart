import 'package:flutter/material.dart';

import '../models/tables/body_measurement.dart';
import '../models/tables/user_profile.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_tokens.dart';
import '../widgets/primitives/app_equal_row.dart';
import '../widgets/primitives/app_text_field.dart';

enum _GoalField {
  weight(
    'Aktuální váha',
    'kg',
    '70',
    BodyMeasurement.minWeightKg,
    BodyMeasurement.maxWeightKg,
  ),
  target(
    'Cílová váha',
    'kg',
    '65',
    BodyMeasurement.minWeightKg,
    BodyMeasurement.maxWeightKg,
  ),
  height('Výška', 'cm', '170', 30, 300),
  kcal('Denní příjem', 'kcal', '1950', 1, 20000, fractionDigits: 0),
  expenditure('Denní výdej', 'kcal', '2500', 1, 20000, fractionDigits: 0),
  protein(
    'Bílkoviny',
    'g',
    '120',
    0,
    2000,
    labelColor: AppColors.macroProteinOver,
  ),
  carbs(
    'Sacharidy',
    'g',
    '225',
    0,
    2000,
    labelColor: AppColors.macroCarbsOver,
  ),
  fat(
    'Tuky',
    'g',
    '65',
    0,
    2000,
    labelColor: AppColors.macroFatOver,
  );

  const _GoalField(
    this.label,
    this.unit,
    this.hint,
    this.min,
    this.max, {
    this.fractionDigits = 2,
    this.labelColor,
  });

  final String label;
  final String unit;
  final String hint;
  final int min;
  final int max;
  final int fractionDigits;
  final Color? labelColor;
}

class EditProfileGoalsDialog extends StatefulWidget {
  const EditProfileGoalsDialog({
    super.key,
    required this.profile,
    required this.onSave,
    this.creatingProfile = false,
  });

  final UserProfile profile;
  final Future<bool> Function(UserProfile) onSave;
  final bool creatingProfile;

  @override
  State<EditProfileGoalsDialog> createState() => _EditProfileGoalsDialogState();
}

class _EditProfileGoalsDialogState extends State<EditProfileGoalsDialog> {
  final _formKey = GlobalKey<FormState>();
  bool _submitted = false;
  bool _saving = false;
  bool _saveFailed = false;
  final _formatters = {
    for (final field in _GoalField.values)
      field: DecimalNumberInputFormatter(
        maxIntegerDigits: field.max.toString().length,
        maxFractionDigits: field.fractionDigits,
        allowDecimalComma: true,
      ),
  };
  late final _controllers = {
    _GoalField.weight: _controller(widget.profile.weightKg),
    _GoalField.target: _controller(widget.profile.targetWeightKg),
    _GoalField.height: _controller(widget.profile.heightCm),
    _GoalField.kcal: _controller(widget.profile.dailyKcalGoal),
    _GoalField.expenditure: _controller(
      widget.profile.dailyKcalExpenditureGoal,
    ),
    _GoalField.protein: _controller(widget.profile.dailyProteinGoal),
    _GoalField.carbs: _controller(widget.profile.dailyCarbsGoal),
    _GoalField.fat: _controller(widget.profile.dailyFatGoal),
  };

  TextEditingController _controller(double? value) => TextEditingController(
    text: (widget.creatingProfile ? null : value)
        ?.toString()
        .replaceFirst(RegExp(r'\.0$'), '')
        .replaceAll('.', ','),
  );

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  double? _parse(String text) {
    final number = double.tryParse(text.trim().replaceAll(',', '.'));
    return number != null && number.isFinite && number >= 0 ? number : null;
  }

  double? _value(_GoalField field) {
    final text = _controllers[field]!.text.trim();
    if (text.isEmpty && widget.creatingProfile) {
      return _parse(field.hint);
    }
    return _parse(text);
  }

  String? _validate(_GoalField field, String? input) {
    final text = input?.trim() ?? '';
    if (text.isEmpty) {
      return widget.creatingProfile ? null : 'Povinný údaj';
    }
    final value = _parse(text);
    if (value == null ||
        !_formatters[field]!.accepts(text) ||
        text.endsWith('.') ||
        text.endsWith(',')) {
      return 'Neplatný údaj';
    }
    if (value < field.min || value > field.max) {
      return '${field.min}–${field.max} ${field.unit}';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_submitted) setState(() => _submitted = true);
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(invalid.first.context);
      return;
    }

    final profile = widget.profile;
    final updated = UserProfile(
      id: profile.id,
      serverUserId: profile.serverUserId,
      email: profile.email,
      name: profile.name,
      age: profile.age,
      gender: profile.gender,
      weightKg: _value(_GoalField.weight)!,
      targetWeightKg: _value(_GoalField.target),
      heightCm: _value(_GoalField.height)!,
      dailyKcalGoal: _value(_GoalField.kcal)!,
      dailyKcalExpenditureGoal: _value(_GoalField.expenditure)!,
      dailyProteinGoal: _value(_GoalField.protein)!,
      dailyCarbsGoal: _value(_GoalField.carbs)!,
      dailyFatGoal: _value(_GoalField.fat)!,
      dailyWaterGoalMl: profile.dailyWaterGoalMl,
    );
    if (!widget.creatingProfile &&
        updated.weightKg == profile.weightKg &&
        updated.targetWeightKg == profile.targetWeightKg &&
        updated.heightCm == profile.heightCm &&
        updated.dailyKcalGoal == profile.dailyKcalGoal &&
        updated.dailyKcalExpenditureGoal ==
            profile.dailyKcalExpenditureGoal &&
        updated.dailyProteinGoal == profile.dailyProteinGoal &&
        updated.dailyCarbsGoal == profile.dailyCarbsGoal &&
        updated.dailyFatGoal == profile.dailyFatGoal) {
      Navigator.of(context).pop(false);
      return;
    }

    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    final saved = await widget.onSave(updated);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
    }
  }

  void _cancel() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: Dialog(
        backgroundColor: AppColors.cardBg,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
          child: Form(
            key: _formKey,
            autovalidateMode: _submitted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Upravit cíle',
                        style: AppTextStyles.screenTitle,
                      ),
                    ),
                    IconButton.filled(
                      onPressed: _saving ? null : _cancel,
                      tooltip: 'Zavřít',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.lightGreen,
                        foregroundColor: AppColors.green,
                      ),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                if (widget.creatingProfile) ...[
                  const Text(
                    'Pro dokončení prvního nastavení vyplňte také své cíle.',
                    style: AppTextStyles.bodyMuted,
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                ],
                const Text('Tělesné cíle', style: AppTextStyles.sectionTitle),
                const SizedBox(height: AppSpacing.itemGap),
                _fieldGroup([
                  _GoalField.weight,
                  _GoalField.target,
                  _GoalField.height,
                ]),
                const SizedBox(height: AppSpacing.sectionGap),
                const Divider(),
                const SizedBox(height: AppSpacing.sectionGap),
                const Text('Kalorické cíle', style: AppTextStyles.sectionTitle),
                const SizedBox(height: AppSpacing.itemGap),
                _field(_GoalField.kcal),
                const SizedBox(height: AppSpacing.itemGap),
                _field(_GoalField.expenditure),
                const SizedBox(height: AppSpacing.itemGap),
                _fieldGroup([
                  _GoalField.protein,
                  _GoalField.carbs,
                  _GoalField.fat,
                ]),
                const SizedBox(height: AppSpacing.sectionLarge),
                if (_saveFailed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.smallGap),
                    child: Text(
                      'Cíle se nepodařilo uložit. Zkuste to znovu.',
                      style: AppTextStyles.body.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    textStyle: AppTextStyles.primaryButtonLabel,
                    backgroundColor: AppColors.green,
                    foregroundColor: AppColors.white,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.button),
                    ),
                  ),
                  child: const Text('Uložit změny'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fieldGroup(List<_GoalField> fields) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
        if (constraints.maxWidth >= 312 * scale) {
          return AppEqualRow(
            crossAxisAlignment: CrossAxisAlignment.start,
            gap: AppSpacing.smallGap,
            children: fields.map(_field).toList(),
          );
        }
        return Column(
          children: [
            for (final field in fields)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.smallGap),
                child: _field(field),
              ),
          ],
        );
      },
    );
  }

  Widget _field(_GoalField field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          field.label,
          style: field.labelColor != null
              ? AppTextStyles.fieldLabel.copyWith(color: field.labelColor)
              : AppTextStyles.fieldLabel,
        ),
        const SizedBox(height: AppSpacing.smallGap),
        AppTextField(
          fieldKey: ValueKey(field.label),
          controller: _controllers[field],
          enabled: !_saving,
          hintText: field.hint,
          keyboardType: TextInputType.numberWithOptions(
            decimal: field.fractionDigits > 0,
          ),
          // Let the numeric formatter reject line breaks in pasted text.
          maxLines: null,
          inputFormatters: [_formatters[field]!],
          fillColor: AppColors.background,
          borderRadius: AppRadii.chip,
          focusedErrorBorderColor: Theme.of(context).colorScheme.error,
          suffixText: field.unit,
          numericUnitStyle: true,
          contentPadding: const EdgeInsets.fromLTRB(
            10,
            AppSpacing.inputVertical,
            2,
            AppSpacing.inputVertical,
          ),
          errorStyle: AppTextStyles.caption.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
          validator: (value) => _validate(field, value),
        ),
      ],
    );
  }
}
