import 'package:flutter/material.dart';

import '../models/tables/activity_log.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import '../widgets/app_tokens.dart';
import '../widgets/primitives/app_card.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/primitives/app_labeled_input_row.dart';
import '../widgets/primitives/app_segmented_tabs.dart';
import '../widgets/primitives/app_text_field.dart';
import '../widgets/save_entry_button.dart';

class CustomActivityScreen extends StatefulWidget {
  final DateTime? selectedDate;
  final ActivityLog? editingLog;
  final Future<void> Function(ActivityLog) onSave;
  final VoidCallback? onCatalogActivity;

  const CustomActivityScreen({
    super.key,
    this.selectedDate,
    this.editingLog,
    required this.onSave,
    this.onCatalogActivity,
  });

  @override
  State<CustomActivityScreen> createState() => _CustomActivityScreenState();
}

class _CustomActivityScreenState extends State<CustomActivityScreen> {
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _energy = TextEditingController();
  final _duration = TextEditingController();
  final _distance = TextEditingController();

  late final DateTime _date;
  bool _saving = false;
  bool _submitted = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final editing = widget.editingLog;
    _date = widget.selectedDate ??
        (editing != null ? DateTime.tryParse(editing.date) : null) ??
        DateTime.now();
    if (editing != null) {
      _name.text = editing.activityName;
      _energy.text = _formatInputNumber(editing.burnedKcal);
      if (editing.durationMinutes > 0) {
        _duration.text = editing.durationMinutes.toString();
      }
      if (editing.distanceKm != null) {
        _distance.text = _formatInputNumber(editing.distanceKm!);
      }
    }
  }

  static String _formatInputNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }

  @override
  void dispose() {
    _name.dispose();
    _energy.dispose();
    _duration.dispose();
    _distance.dispose();
    super.dispose();
  }

  double? _parseNumber(String value) {
    return double.tryParse(value.trim().replaceAll(',', '.'));
  }

  String? _validateNumber(
    String? value, {
    bool optional = false,
    bool integer = false,
    double? max,
  }) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return optional || !_submitted ? null : 'Povinný údaj';
    }

    final number = _parseNumber(text);

    if (number == null || !number.isFinite || number <= 0) {
      return 'Neplatná hodnota';
    }

    if (integer && int.tryParse(text) == null) {
      return 'Celé minuty';
    }

    if (max != null && number > max) {
      return 'Maximum ${max.toStringAsFixed(0)}';
    }

    return null;
  }

  Future<void> _saveActivity() async {
    if (_saving) return;

    setState(() {
      _submitted = true;
    });

    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _saving = true;
      _saveError = null;
    });

    final editing = widget.editingLog;
    final activity = ActivityLog(
      id: editing?.id,
      activityId: null,
      activityName: _name.text.trim(),
      burnedKcal: _parseNumber(_energy.text)!,
      durationMinutes: int.parse(_duration.text.trim()),
      distanceKm: _parseNumber(_distance.text),
      date: editing?.date ??
          '${_date.year}-'
          '${_date.month.toString().padLeft(2, '0')}-'
          '${_date.day.toString().padLeft(2, '0')}',
    );

    try {
      await widget.onSave(activity);

      if (!mounted) return;

      Navigator.of(context).pop(activity);
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _saving = false;
        _saveError = 'Aktivitu se nepodařilo uložit.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppFormScaffold(
      header: AppScreenHeader(
        title: 'Zápis aktivity',
        createdAt: _date,
        onBack: () {
          if (!_saving) Navigator.maybePop(context);
        },
      ),
      bodyPadding: const EdgeInsets.fromLTRB(
        AppSpacing.pageHorizontal,
        AppSpacing.smallGap,
        AppSpacing.pageHorizontal,
        AppSpacing.pageVertical,
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.editingLog == null || widget.onCatalogActivity != null) ...[
              AppSegmentedTabs(
                tabs: const ['Ze seznamu', 'Vlastní aktivita'],
                selectedIndex: 1,
                enabled: !_saving,
                trackRadius: AppRadii.pill,
                tabRadius: AppRadii.banner,
                tabPadding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 12,
                ),
                onChanged: (index) {
                  if (index == 0) widget.onCatalogActivity?.call();
                },
              ),
              const SizedBox(height: AppSpacing.sectionGap),
            ],
            const Text('Název aktivity', style: AppTextStyles.fieldLabel),
            const SizedBox(height: AppSpacing.smallGap),
            AppTextField(
              controller: _name,
              enabled: !_saving,
              textCapitalization: TextCapitalization.sentences,
              hintText: 'Chůze',
              validator: (value) {
                if (_submitted && (value == null || value.trim().isEmpty)) {
                  return 'Zadejte název aktivity';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            const Text(
              'Aktivita · podrobnosti',
              style: AppTextStyles.sectionTitle,
            ),
            const SizedBox(height: AppSpacing.itemGap),
            AppCard(
              child: Column(
                children: [
                  AppLabeledInputRow(
                    label: 'Vydaná energie',
                    hintText: '30',
                    unit: 'kcal',
                    controller: _energy,
                    enabled: !_saving,
                    validator: (value) => _validateNumber(value, max: 9999),
                  ),
                  const Divider(color: AppColors.border, height: 20),
                  AppLabeledInputRow(
                    label: 'Doba trvání',
                    hintText: '30',
                    unit: 'min',
                    controller: _duration,
                    enabled: !_saving,
                    integerOnly: true,
                    validator: (value) =>
                        _validateNumber(value, integer: true, max: 1440),
                  ),
                  const Divider(color: AppColors.border, height: 20),
                  AppLabeledInputRow(
                    label: 'Vzdálenost',
                    subtitle: 'Nepovinné',
                    hintText: '10',
                    unit: 'km',
                    controller: _distance,
                    enabled: !_saving,
                    validator: (value) =>
                        _validateNumber(value, optional: true, max: 1000),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            const AppTintedBanner(
              backgroundColor: AppColors.infoBannerBg,
              padding: EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    color: AppColors.infoBannerAccent,
                    size: 22,
                  ),
                  SizedBox(width: AppSpacing.itemGap),
                  Expanded(
                    child: Text(
                      'Zadejte pouze kalorie vydané na '
                      'aktivitu bez bazálního metabolismu. '
                      'Ten už počítáme automaticky.',
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      footer: SaveEntryButton(
        onPressed: _saveActivity,
        loading: _saving,
        errorMessage: _saveError,
        label: widget.editingLog != null ? 'Uložit změny' : 'Zapsat do deníku',
      ),
    );
  }
}
