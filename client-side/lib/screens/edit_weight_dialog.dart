import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/tables/body_measurement.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_tokens.dart';
import '../widgets/diary_date_header.dart';
import '../widgets/overview_detail_widgets.dart';
import '../widgets/primitives/app_text_field.dart';
import '../widgets/weight_chart.dart';

class EditWeightDialog extends StatefulWidget {
  const EditWeightDialog({
    super.key,
    required this.database,
    required this.today,
    this.measurement,
  });

  final UserDatabase database;
  final DateTime today;
  final BodyMeasurement? measurement;

  @override
  State<EditWeightDialog> createState() => _EditWeightDialogState();
}

class _EditWeightDialogState extends State<EditWeightDialog> {
  final _form = GlobalKey<FormState>();
  final _formatter = DecimalNumberInputFormatter(
    maxIntegerDigits: BodyMeasurement.maxWeightKg.toString().length,
    maxFractionDigits: 2,
    allowDecimalComma: true,
  );
  late final _weight = TextEditingController(
    text: widget.measurement == null
        ? ''
        : weightNumber(widget.measurement!.weightKg),
  );
  late DateTime _date =
      DateTime.tryParse(widget.measurement?.date ?? '') ?? widget.today;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  double? _parse(String text) => double.tryParse(text.replaceAll(',', '.'));

  String? _validate(String? input) {
    final text = input?.trim() ?? '';
    if (text.isEmpty) return 'Zadejte hmotnost.';
    final value = _parse(text);
    if (value == null ||
        !_formatter.accepts(text) ||
        text.endsWith('.') ||
        text.endsWith(',')) {
      return 'Zadejte číslo s nejvýše dvěma desetinnými místy.';
    }
    if (value < BodyMeasurement.minWeightKg ||
        value > BodyMeasurement.maxWeightKg) {
      return '${BodyMeasurement.minWeightKg}–${BodyMeasurement.maxWeightKg} kg';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final selected = await showDiaryDatePickerDialog(
      context: context,
      initialDate: _date.isAfter(widget.today) ? widget.today : _date,
      today: widget.today,
    );
    if (mounted && selected != null) setState(() => _date = selected);
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    if (_date.isAfter(widget.today)) {
      setState(() => _error = 'Datum měření nesmí být v budoucnosti.');
      return;
    }
    final previous = widget.measurement;
    final date = DiaryDateUtils.formatDateKey(_date);
    final weightKg = _parse(_weight.text.trim())!;
    if (previous != null &&
        date == previous.date &&
        weightKg == previous.weightKg) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    final measurement =
        previous?.copyWith(date: date, weightKg: weightKg) ??
        BodyMeasurement(date: date, weightKg: weightKg);
    try {
      late final BodyMeasurement saved;
      if (previous == null) {
        final id = await widget.database.insertBodyMeasurement(measurement);
        saved = measurement.copyWith(id: id);
      } else {
        if (await widget.database.updateBodyMeasurement(measurement) != 1) {
          throw StateError('The measurement no longer exists');
        }
        saved = measurement;
      }
      if (mounted) Navigator.of(context).pop(saved);
    } on DuplicateBodyMeasurementDate {
      _showError(
        'Pro toto datum už je uložené měření. Vyberte jiný den nebo upravte existující záznam.',
      );
    } catch (_) {
      _showError('Hmotnost se nepodařilo uložit. Zkuste to znovu.');
    }
  }

  void _showError(String error) {
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: OverviewDetailDialog(
        title: widget.measurement == null
            ? 'Přidat hmotnost'
            : 'Upravit hmotnost',
        onClose: _saving ? null : () => Navigator.pop(context),
        maxWidth: 420,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Hmotnost', style: AppTextStyles.fieldLabel),
              const SizedBox(height: AppSpacing.smallGap),
              AppTextField(
                fieldKey: const ValueKey('measurement-weight'),
                controller: _weight,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [_formatter],
                validator: _validate,
                suffixText: 'kg',
                suffixStyle: AppTextStyles.bodyMuted,
                fillColor: AppColors.background,
                borderRadius: AppRadii.chip,
              ),
              const SizedBox(height: AppSpacing.itemGap),
              const Text('Datum měření', style: AppTextStyles.fieldLabel),
              const SizedBox(height: AppSpacing.smallGap),
              OutlinedButton(
                onPressed: _saving ? null : _pickDate,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.inputHorizontal,
                    vertical: AppSpacing.inputVertical,
                  ),
                  foregroundColor: AppColors.darkGreen,
                  backgroundColor: AppColors.background,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.chip),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        measurementDateLabel(_date),
                        style: AppTextStyles.body,
                      ),
                    ),
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                      color: AppColors.green,
                    ),
                  ],
                ),
              ),
              if (_error case final String error)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.smallGap),
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.itemGap),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: AppColors.white,
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.chip),
                  ),
                ),
                onPressed: _saving ? null : _save,
                child: const Text('Uložit'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
