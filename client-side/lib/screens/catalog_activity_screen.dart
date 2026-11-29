import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/tables/activity.dart';
import '../models/tables/activity_log.dart';
import '../models/tables/user_profile.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import '../widgets/app_tokens.dart';
import '../widgets/primitives/app_card.dart';
import '../widgets/primitives/app_controls.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/primitives/app_labeled_input_row.dart';
import '../widgets/primitives/app_search_bar.dart';
import '../widgets/primitives/app_segmented_tabs.dart';
import '../widgets/save_entry_button.dart';

class CatalogActivityScreen extends StatefulWidget {
  final DateTime? selectedDate;
  final Future<void> Function(ActivityLog) onSave;
  final VoidCallback? onCustomActivity;

  const CatalogActivityScreen({
    super.key,
    this.selectedDate,
    required this.onSave,
    this.onCustomActivity,
  });

  @override
  State<CatalogActivityScreen> createState() => _CatalogActivityScreenState();
}

class _CatalogActivityScreenState extends State<CatalogActivityScreen> {
  final _database = UserDatabase.instance;
  final _formKey = GlobalKey<FormState>();

  final _search = TextEditingController();
  final _duration = TextEditingController();
  final _distance = TextEditingController();

  List<Activity> _activities = [];
  Activity? _selected;
  UserProfile? _profile;

  late final DateTime _date;

  bool _loading = true;
  bool _saving = false;
  bool _submitted = false;

  String? _loadError;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _date = widget.selectedDate ?? DateTime.now();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final activities = await _database.getAllActivities();
      final profile = await _database.getUserProfile();

      if (!mounted) return;

      setState(() {
        _activities = activities;
        _profile = profile;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _loadError = 'Aktivity se nepodařilo načíst.';
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _duration.dispose();
    _distance.dispose();
    super.dispose();
  }

  List<Activity> get _filteredActivities {
    final query = _search.text.trim().toLowerCase();

    if (query.isEmpty) return [];

    return _activities
        .where((activity) => activity.name.toLowerCase().contains(query))
        .toList();
  }

  int? get _minutes => int.tryParse(_duration.text.trim());

  double? get _distanceKm =>
      double.tryParse(_distance.text.trim().replaceAll(',', '.'));

  double? get _estimatedKcal {
    final activity = _selected;
    final minutes = _minutes;

    if (activity == null || minutes == null || minutes <= 0) {
      return null;
    }

    if (activity.hasDistance && _distance.text.trim().isNotEmpty) {
      final distance = _distanceKm;

      if (distance == null || !distance.isFinite || distance <= 0) {
        return null;
      }
    }

    return activity.calculateBurnedKcal(
      durationMinutes: minutes,
      distanceKm: activity.hasDistance ? _distanceKm : null,
      weightKg: _profile?.weightKg ?? 70.0,
      heightCm: _profile?.heightCm ?? 170.0,
      age: _profile?.age ?? 25,
      gender: _profile?.gender ?? 'F',
    );
  }

  void _selectActivity(Activity activity) {
    setState(() {
      _selected = activity;
      _search.text = activity.name;
      _distance.clear();
      _saveError = null;
    });

    FocusScope.of(context).unfocus();
  }

  Future<void> _saveActivity() async {
    if (_saving) return;

    setState(() {
      _submitted = true;
      _saveError = null;
    });

    if (_selected == null) {
      setState(() {
        _saveError = 'Vyberte aktivitu ze seznamu.';
      });
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    final kcal = _estimatedKcal;

    if (kcal == null || !kcal.isFinite || kcal <= 0) return;

    FocusScope.of(context).unfocus();

    setState(() => _saving = true);

    final log = ActivityLog(
      activityId: _selected!.id,
      activityName: _selected!.name,
      durationMinutes: _minutes!,
      distanceKm: _selected!.hasDistance ? _distanceKm : null,
      burnedKcal: kcal,
      date:
          '${_date.year}-'
          '${_date.month.toString().padLeft(2, '0')}-'
          '${_date.day.toString().padLeft(2, '0')}',
    );

    try {
      await widget.onSave(log);

      if (!mounted) return;

      Navigator.of(context).pop(log);
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _saving = false;
        _saveError = 'Aktivitu se nepodařilo uložit.';
      });
    }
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

    final number = double.tryParse(text.replaceAll(',', '.'));

    if (number == null || !number.isFinite || number <= 0) {
      return 'Neplatná hodnota';
    }

    if (integer && int.tryParse(text) == null) {
      return 'Celé minuty';
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final kcal = _estimatedKcal;

    return AppFormScaffold(
      header: AppScreenHeader(
        title: 'Zápis aktivity',
        createdAt: _date,
        onBack: () {
          if (!_saving) Navigator.maybePop(context);
        },
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: _submitted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSegmentedTabs(
              tabs: const ['Ze seznamu', 'Vlastní aktivita'],
              selectedIndex: 0,
              enabled: !_saving,
              onChanged: (index) {
                if (index == 1) widget.onCustomActivity?.call();
              },
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            if (_selected == null) ...[
              AppSearchBar(
                controller: _search,
                enabled: !_saving,
                onChanged: (_) => setState(() {}),
                hintText: 'Vyhledat aktivitu',
              ),
              const SizedBox(height: AppSpacing.sectionGap),
            ],
            if (_loading)
              const Center(
                child: CircularProgressIndicator(color: AppColors.green),
              )
            else if (_loadError != null)
              Text(_loadError!)
            else if (_search.text.trim().isNotEmpty && _selected == null)
              if (_filteredActivities.isEmpty)
                const Text('Žádná aktivita nebyla nalezena.')
              else
                _buildActivityList(),
            if (_selected != null) ...[
              AppTintedBanner(
                backgroundColor: AppColors.lightGreen,
                borderRadius: AppRadii.button,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.directions_run,
                      color: AppColors.green,
                    ),
                    const SizedBox(width: AppSpacing.itemGap),
                    Expanded(
                      child: Text(
                        _selected!.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkGreen,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Změnit aktivitu',
                      icon: const Icon(
                        Icons.close,
                        color: AppColors.green,
                      ),
                      onPressed: _saving
                          ? null
                          : () {
                              setState(() {
                                _selected = null;
                                _search.clear();
                                _duration.clear();
                                _distance.clear();
                                _saveError = null;
                                _submitted = false;
                              });
                            },
                    ),
                  ],
                ),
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
                      label: 'Doba trvání',
                      hintText: '30',
                      unit: 'min',
                      controller: _duration,
                      enabled: !_saving,
                      integerOnly: true,
                      onChanged: (_) => setState(() {}),
                      validator: (value) =>
                          _validateNumber(value, integer: true),
                    ),
                    if (_selected!.hasDistance) ...[
                      const Divider(color: AppColors.border, height: 20),
                      AppLabeledInputRow(
                        label: 'Vzdálenost',
                        subtitle: 'Nepovinné',
                        hintText: '5',
                        unit: 'km',
                        controller: _distance,
                        enabled: !_saving,
                        onChanged: (_) => setState(() {}),
                        validator: (value) =>
                            _validateNumber(value, optional: true),
                      ),
                      const Divider(color: AppColors.border, height: 20),
                      AppKeyValueRow(
                        label: 'Průměrné tempo',
                        value: Activity.formatAveragePace(
                          _minutes ?? 0,
                          _distanceKm != null && _distanceKm!.isFinite
                              ? _distanceKm
                              : null,
                        ),
                      ),
                    ],
                    const Divider(color: AppColors.border, height: 20),
                    AppKeyValueRow(
                      label: 'Vydaná energie',
                      value: kcal == null
                          ? '— kcal'
                          : '${kcal.toStringAsFixed(0)} kcal',
                      labelStyle: const TextStyle(
                        color: AppColors.darkGreen,
                        fontWeight: FontWeight.w600,
                      ),
                      valueStyle: const TextStyle(
                        color: AppColors.green,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              Text(
                _profile == null
                    ? 'Orientační odhad podle výchozích údajů.'
                    : 'Orientační odhad podle údajů z profilu.',
                style: const TextStyle(
                  color: AppColors.hint,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
      ),
      footer: SaveEntryButton(
        onPressed: _saveActivity,
        loading: _saving,
        errorMessage: _saveError,
      ),
    );
  }

  Widget _buildActivityList() {
    return AppCard(
      padding: EdgeInsets.zero,
      borderRadius: AppRadii.segmentedTrack,
      child: Column(
        children: [
          for (final activity in _filteredActivities)
            ListTile(
              enabled: !_saving,
              selected: _selected?.id == activity.id,
              leading: const Icon(Icons.directions_run, color: AppColors.green),
              title: Text(activity.name),
              trailing: _selected?.id == activity.id
                  ? const Icon(Icons.check_circle, color: AppColors.green)
                  : const Icon(Icons.chevron_right),
              onTap: () => _selectActivity(activity),
            ),
        ],
      ),
    );
  }
}
