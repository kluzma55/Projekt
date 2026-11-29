import 'package:flutter/material.dart';

import '../widgets/app_screen_header.dart';
import '../widgets/save_entry_button.dart';
import '../widgets/app_colors.dart';

import '../models/tables/activity_log.dart';

class CustomActivityScreen extends StatefulWidget {
  final DateTime? selectedDate;
  final Future<void> Function(ActivityLog) onSave;
  final VoidCallback? onCatalogActivity;

  const CustomActivityScreen({
    super.key,
    this.selectedDate,
    required this.onSave,
    this.onCatalogActivity,
  });

  @override
  State<CustomActivityScreen> createState() => _CustomActivityScreenState();
}

class _CustomActivityScreenState extends State<CustomActivityScreen> {
  static const background = AppColors.background;
  static const green = AppColors.green;
  static const darkGreen = AppColors.darkGreen;
  static const lightGreen = AppColors.lightGreen;
  static const borderColor = AppColors.border;
  static const hintColor = AppColors.hint;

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
    _date = widget.selectedDate ?? DateTime.now();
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
  }) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return optional ? null : 'Povinný údaj';
    }

    final number = _parseNumber(text);

    if (number == null || !number.isFinite || number <= 0) {
      return 'Neplatná hodnota';
    }

    if (integer && int.tryParse(text) == null) {
      return 'Celé minuty';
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

    final activity = ActivityLog(
      activityId: null,
      activityName: _name.text.trim(),
      burnedKcal: _parseNumber(_energy.text)!,
      durationMinutes: int.parse(_duration.text.trim()),
      distanceKm: _parseNumber(_distance.text),
      date:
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

  OutlineInputBorder _border(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: Column(
        children: [
          AppScreenHeader(
            title: 'Zápis aktivity',
            createdAt: _date,
            onBack: () {
              if (!_saving) Navigator.maybePop(context);
            },
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Form(
                key: _formKey,
                autovalidateMode: _submitted
                    ? AutovalidateMode.onUserInteraction
                    : AutovalidateMode.disabled,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: lightGreen,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: _saving ? null : widget.onCatalogActivity,
                              child: const Padding(
                                padding: EdgeInsets.all(12),
                                child: Center(
                                  child: Text(
                                    'Ze seznamu',
                                    style: TextStyle(color: AppColors.muted),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Center(
                                child: Text(
                                  'Vlastní aktivita',
                                  style: TextStyle(
                                    color: green,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    const Text(
                      'Název aktivity',
                      style: TextStyle(
                        fontSize: 15,
                        color: darkGreen,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 8),

                    TextFormField(
                      cursorColor: AppColors.green,
                      controller: _name,
                      enabled: !_saving,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Chůze',
                        hintStyle: const TextStyle(color: hintColor),
                        filled: true,
                        fillColor: Colors.white,
                        border: _border(borderColor),
                        enabledBorder: _border(borderColor),
                        focusedBorder: _border(green),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Zadejte název aktivity';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 20),

                    const Text(
                      'Aktivita · podrobnosti',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: darkGreen,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          _activityField(
                            'Vydaná energie',
                            '30',
                            'kcal',
                            _energy,
                          ),

                          const Divider(color: borderColor),

                          _activityField(
                            'Doba trvání',
                            '30',
                            'min',
                            _duration,
                            integer: true,
                          ),

                          const Divider(color: borderColor),

                          _activityField(
                            'Vzdálenost',
                            '10',
                            'km',
                            _distance,
                            optional: true,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFEBDE),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: Color(0xFFB19A4A),
                            size: 22,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Zadejte pouze kalorie vydané na '
                              'aktivitu bez bazálního metabolismu. '
                              'Ten už počítáme automaticky.',
                              style: TextStyle(
                                color: darkGreen,
                                fontSize: 14,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),

          SaveEntryButton(
            onPressed: _saveActivity,
            loading: _saving,
            errorMessage: _saveError,
          ),
        ],
      ),
    );
  }

  Widget _activityField(
    String label,
    String hint,
    String unit,
    TextEditingController controller, {
    bool optional = false,
    bool integer = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 16, color: darkGreen),
              ),
              if (optional)
                const Text(
                  'Nepovinné',
                  style: TextStyle(fontSize: 11, color: hintColor),
                ),
            ],
          ),
        ),
        SizedBox(
          width: 132,
          child: TextFormField(
            cursorColor: AppColors.green,
            controller: controller,
            enabled: !_saving,
            keyboardType: TextInputType.numberWithOptions(decimal: !integer),
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(
                color: hintColor,
                fontStyle: FontStyle.italic,
              ),
              suffixIcon: Padding(
                padding: const EdgeInsets.only(left: 6, right: 10),
                child: Text(
                  unit,
                  style: const TextStyle(
                    color: Color(0xFF858B80),
                    fontSize: 12,
                  ),
                ),
              ),
              suffixIconConstraints: const BoxConstraints(
                minWidth: 0,
                minHeight: 0,
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 12,
              ),
              border: _border(borderColor),
              enabledBorder: _border(borderColor),
              focusedBorder: _border(green),
              errorStyle: const TextStyle(fontSize: 10),
            ),
            validator: (value) =>
                _validateNumber(value, optional: optional, integer: integer),
          ),
        ),
      ],
    );
  }
}
