import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/tables/activity.dart';
import '../models/tables/activity_log.dart';
import '../models/tables/user_profile.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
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

  OutlineInputBorder _border(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kcal = _estimatedKcal;

    return Scaffold(
      backgroundColor: AppColors.background,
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
                    _buildTabs(),

                    const SizedBox(height: 20),

                    if (_selected == null)
                      TextFormField(
                        cursorColor: AppColors.green,
                        controller: _search,
                        enabled: !_saving,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Vyhledat aktivitu',
                          prefixIcon: const Icon(
                            Icons.search,
                            color: AppColors.green,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          border: _border(AppColors.border),
                          enabledBorder: _border(AppColors.border),
                          focusedBorder: _border(AppColors.green),
                        ),
                      ),

                    const SizedBox(height: 16),

                    if (_loading)
                      const Center(child: CircularProgressIndicator())
                    else if (_loadError != null)
                      Text(_loadError!)
                    else if (_search.text.trim().isNotEmpty &&
                        _selected == null)
                      if (_filteredActivities.isEmpty)
                        const Text('Žádná aktivita nebyla nalezena.')
                      else
                        _buildActivityList(),

                    if (_selected != null) ...[
                      const SizedBox(height: 20),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F6E8),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.directions_run,
                              color: AppColors.green,
                            ),
                            const SizedBox(width: 12),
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

                      const Text(
                        'Aktivita · podrobnosti',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkGreen,
                        ),
                      ),

                      const SizedBox(height: 12),

                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          children: [
                            _numberField(
                              'Doba trvání',
                              '30',
                              'min',
                              _duration,
                              integer: true,
                            ),

                            if (_selected!.hasDistance) ...[
                              const Divider(color: AppColors.border),

                              _numberField(
                                'Vzdálenost',
                                '5',
                                'km',
                                _distance,
                                optional: true,
                              ),

                              const Divider(color: AppColors.border),

                              Row(
                                children: [
                                  const Expanded(child: Text('Průměrné tempo')),
                                  Text(
                                    Activity.formatAveragePace(
                                      _minutes ?? 0,
                                      _distanceKm != null &&
                                              _distanceKm!.isFinite
                                          ? _distanceKm
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                            ],

                            const Divider(color: AppColors.border),

                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Vydaná energie',
                                    style: TextStyle(
                                      color: AppColors.darkGreen,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  kcal == null
                                      ? '— kcal'
                                      : '${kcal.toStringAsFixed(0)} kcal',
                                  style: const TextStyle(
                                    color: AppColors.green,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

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

  Widget _buildTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.lightGreen,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Center(
                child: Text(
                  'Ze seznamu',
                  style: TextStyle(
                    color: AppColors.green,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: _saving ? null : widget.onCustomActivity,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Center(
                  child: Text(
                    'Vlastní aktivita',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityList() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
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

  Widget _numberField(
    String label,
    String hint,
    String unit,
    TextEditingController controller, {
    bool optional = false,
    bool integer = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  color: AppColors.darkGreen,
                ),
              ),
              if (optional)
                const Text(
                  'Nepovinné',
                  style: TextStyle(fontSize: 11, color: AppColors.hint),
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
            onChanged: (value) {
              setState(() {});
            },
            keyboardType: TextInputType.numberWithOptions(decimal: !integer),
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(
                color: AppColors.hint,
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
              border: _border(AppColors.border),
              enabledBorder: _border(AppColors.border),
              focusedBorder: _border(AppColors.green),
              errorStyle: const TextStyle(fontSize: 10),
            ),
            validator: (value) {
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
            },
          ),
        ),
      ],
    );
  }
}
