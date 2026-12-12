import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/tables/activity.dart';
import '../models/tables/activity_log.dart';
import '../models/tables/user_profile.dart';
import '../services/search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import '../widgets/app_tokens.dart';
import '../widgets/primitives/app_card.dart';
import '../widgets/primitives/app_controls.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/primitives/app_labeled_input_row.dart';
import '../widgets/primitives/app_search_bar.dart';
import '../widgets/primitives/app_search_states.dart';
import '../widgets/primitives/app_segmented_tabs.dart';
import '../widgets/save_entry_button.dart';

class CatalogActivityScreen extends StatefulWidget {
  final DateTime? selectedDate;
  final ActivityLog? editingLog;
  final Future<void> Function(ActivityLog) onSave;
  final Future<void> Function(ActivityLog)? onDelete;
  final VoidCallback? onDeleted;
  final VoidCallback? onCustomActivity;
  final UserDatabase? userDatabase;

  const CatalogActivityScreen({
    super.key,
    this.selectedDate,
    this.editingLog,
    required this.onSave,
    this.onDelete,
    this.onDeleted,
    this.onCustomActivity,
    this.userDatabase,
  });

  @override
  State<CatalogActivityScreen> createState() => _CatalogActivityScreenState();
}

class _CatalogActivityScreenState extends State<CatalogActivityScreen> {
  UserDatabase get _database => widget.userDatabase ?? UserDatabase.instance;
  final _formKey = GlobalKey<FormState>();

  final _search = TextEditingController();
  final _duration = TextEditingController();
  final _distance = TextEditingController();
  final _distanceFocusNode = FocusNode();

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
    final editing = widget.editingLog;
    _date = widget.selectedDate ??
        (editing != null ? DateTime.tryParse(editing.date) : null) ??
        DateTime.now();
    if (editing != null) {
      if (editing.durationMinutes > 0) {
        _duration.text = editing.durationMinutes.toString();
      }
      if (editing.distanceKm != null) {
        _distance.text = _formatInputNumber(editing.distanceKm!);
      }
    }
    _loadData();
  }

  static String _formatInputNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }

  Future<void> _loadData() async {
    try {
      final activities = await _database.getAllActivities();
      final profile = await _database.getUserProfile();

      Activity? preselected;
      final editing = widget.editingLog;
      if (editing != null && editing.activityId != null) {
        for (final activity in activities) {
          if (activity.id == editing.activityId) {
            preselected = activity;
            break;
          }
        }
      }

      if (!mounted) return;

      setState(() {
        _activities = activities;
        _profile = profile;
        if (preselected != null) {
          _selected = preselected;
          _search.text = preselected.name;
        }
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
    _distanceFocusNode.dispose();
    super.dispose();
  }

  List<Activity> get _filteredActivities {
    final query = _search.text.trim();
    if (query.isEmpty) return [];

    final ranked = <({Activity activity, int rank, int index})>[];
    for (int i = 0; i < _activities.length; i++) {
      final activity = _activities[i];
      final rank = SearchService.matchRank([activity.name], query);
      if (rank >= 0) {
        ranked.add((activity: activity, rank: rank, index: i));
      }
    }
    ranked.sort((a, b) {
      final rankCmp = a.rank.compareTo(b.rank);
      return rankCmp != 0 ? rankCmp : a.index.compareTo(b.index);
    });
    return ranked.map((entry) => entry.activity).toList();
  }

  int? get _minutes => int.tryParse(_duration.text.trim());

  double? get _distanceKm =>
      double.tryParse(_distance.text.trim().replaceAll(',', '.'));

  double? get _estimatedKcal {
    final activity = _selected;
    final minutes = _minutes;

    if (activity == null || minutes == null || minutes <= 0 || minutes > 1440) {
      return null;
    }

    if (activity.hasDistance && _distance.text.trim().isNotEmpty) {
      final distance = _distanceKm;

      if (distance == null ||
          !distance.isFinite ||
          distance <= 0 ||
          distance > 1000) {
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
      _saveError = null;
    });

    if (_selected == null) {
      setState(() {
        _saveError = 'Vyberte aktivitu ze seznamu.';
      });
      return;
    }

    setState(() {
      _submitted = true;
    });

    if (!_formKey.currentState!.validate()) return;

    final kcal = _estimatedKcal;

    if (kcal == null || !kcal.isFinite || kcal <= 0) return;

    FocusScope.of(context).unfocus();

    final editing = widget.editingLog;
    final distanceKm = _selected!.hasDistance ? _distanceKm : null;
    if (editing != null &&
        _selected!.id == editing.activityId &&
        _minutes == editing.durationMinutes &&
        distanceKm == editing.distanceKm &&
        (kcal - editing.burnedKcal).abs() < 0.001) {
      Navigator.of(context).pop();
      return;
    }

    setState(() => _saving = true);

    final log = ActivityLog(
      id: editing?.id,
      activityId: _selected!.id,
      activityName: _selected!.name,
      durationMinutes: _minutes!,
      distanceKm: distanceKm,
      burnedKcal: kcal,
      date: editing?.date ??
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

  Future<void> _confirmAndDeleteActivity() async {
    final editing = widget.editingLog;
    if (_saving || editing == null) return;
    FocusScope.of(context).unfocus();

    final confirmed = await showDeleteConfirmDialog(
      context,
      title: 'Smazat záznam?',
      message:
          'Opravdu chcete odstranit aktivitu „${editing.activityName}“ z deníku?',
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      if (widget.onDelete != null) {
        await widget.onDelete!(editing);
      } else {
        final id = editing.id;
        if (id == null) {
          throw StateError('Missing activity log id');
        }
        final deletedRows = await _database.deleteActivityLog(id);
        if (deletedRows <= 0) {
          throw StateError('Activity log no longer exists');
        }
      }
      if (!mounted) return;
      widget.onDeleted?.call();
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = 'Záznam se nepodařilo smazat.';
      });
    }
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

    final number = double.tryParse(text.replaceAll(',', '.'));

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

  @override
  Widget build(BuildContext context) {
    final kcal = _estimatedKcal;
    final hasQuery = _search.text.trim().isNotEmpty;

    return AppFormScaffold(
      header: AppScreenHeader(
        title: 'Zápis aktivity',
        createdAt: _date,
        onBack: () {
          if (!_saving) Navigator.maybePop(context);
        },
      ),
      scrollable: false,
      bodyPadding: EdgeInsets.zero,
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.editingLog == null ||
                widget.onCustomActivity != null ||
                _selected == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.pageHorizontal,
                  AppSpacing.smallGap,
                  AppSpacing.pageHorizontal,
                  AppSpacing.sectionGap,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.editingLog == null ||
                        widget.onCustomActivity != null)
                      AppSegmentedTabs(
                        tabs: const ['Ze seznamu', 'Vlastní aktivita'],
                        selectedIndex: 0,
                        enabled: !_saving,
                        trackRadius: AppRadii.pill,
                        tabRadius: AppRadii.banner,
                        tabPadding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 12,
                        ),
                        onChanged: (index) {
                          if (index == 1) widget.onCustomActivity?.call();
                        },
                      ),
                    if (_selected == null) ...[
                      if (widget.editingLog == null ||
                          widget.onCustomActivity != null)
                        const SizedBox(height: AppSpacing.sectionGap),
                      AppSearchBar(
                        controller: _search,
                        enabled: !_saving,
                        onChanged: (_) => setState(() {}),
                        hintText: 'Vyhledat aktivitu',
                      ),
                      if (!_loading && _loadError == null && hasQuery) ...[
                        const SizedBox(height: 18),
                        AppSearchResultsHeader(
                          label: 'Nalezené aktivity',
                          count: _filteredActivities.length,
                        ),
                      ],
                    ],
                  ],
                ),
              )
            else
              const SizedBox(height: AppSpacing.pageVertical),
            if (_selected == null)
              Expanded(child: _buildSearchResultsBody())
            else
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pageHorizontal,
                    0,
                    AppSpacing.pageHorizontal,
                    AppSpacing.pageVertical,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTintedBanner(
                        backgroundColor: AppColors.lightGreen,
                        borderRadius: AppRadii.banner,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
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
                              borderRadius: AppRadii.pill,
                              textInputAction: _selected!.hasDistance
                                  ? TextInputAction.next
                                  : TextInputAction.done,
                              onFieldSubmitted: (_) {
                                if (_selected!.hasDistance) {
                                  _distanceFocusNode.requestFocus();
                                } else {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                }
                              },
                              onChanged: (_) => setState(() {}),
                              validator: (value) => _validateNumber(
                                value,
                                integer: true,
                                max: 1440,
                              ),
                            ),
                            if (_selected!.hasDistance) ...[
                              const Divider(
                                color: AppColors.border,
                                height: 20,
                              ),
                              AppLabeledInputRow(
                                label: 'Vzdálenost',
                                subtitle: 'Nepovinné',
                                hintText: '5',
                                unit: 'km',
                                controller: _distance,
                                focusNode: _distanceFocusNode,
                                enabled: !_saving,
                                borderRadius: AppRadii.pill,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) =>
                                    FocusManager.instance.primaryFocus?.unfocus(),
                                onChanged: (_) => setState(() {}),
                                validator: (value) => _validateNumber(
                                  value,
                                  optional: true,
                                  max: 1000,
                                ),
                              ),
                              const Divider(
                                color: AppColors.border,
                                height: 20,
                              ),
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
                  ),
                ),
              ),
          ],
        ),
      ),
      footer: _selected == null
          ? null
          : widget.editingLog != null
              ? AppActionFooter(
                  secondaryButtonKey:
                      const Key('catalog_activity_delete_button'),
                  secondaryLabel: 'Smazat záznam',
                  secondaryDestructive: true,
                  onSecondaryPressed: _confirmAndDeleteActivity,
                  primaryButtonKey: const Key('catalog_activity_save_button'),
                  primaryLabel: 'Uložit změny',
                  onPrimaryPressed: _saveActivity,
                  loading: _saving,
                  errorMessage: _saveError,
                )
              : SaveEntryButton(
                  onPressed: _saveActivity,
                  loading: _saving,
                  errorMessage: _saveError,
                  label: 'Zapsat do deníku',
                ),
    );
  }

  Widget _buildSearchResultsBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.green),
      );
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            _loadError!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: AppColors.muted),
          ),
        ),
      );
    }

    if (_search.text.trim().isEmpty) {
      return const AppSearchStatusView(
        icon: Icons.search,
        title: 'Začněte psát název aktivity.',
      );
    }

    if (_filteredActivities.isEmpty) {
      return const AppSearchStatusView(
        icon: Icons.search_off,
        title: 'Nebyla nalezena žádná aktivita.',
        subtitle: 'Zkuste upravit hledaný výraz.',
        titleColor: AppColors.darkGreen,
        titleWeight: FontWeight.w600,
      );
    }

    return _buildActivityList();
  }

  Widget _buildActivityList() {
    return ListView.separated(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageHorizontal,
        0,
        AppSpacing.pageHorizontal,
        AppSpacing.pageHorizontal,
      ),
      itemCount: _filteredActivities.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, thickness: 1, color: AppColors.border),
      itemBuilder: (context, index) {
        final activity = _filteredActivities[index];
        final sampleKcal = activity
            .calculateBurnedKcal(
              durationMinutes: 30,
              weightKg: _profile?.weightKg ?? 70.0,
              heightCm: _profile?.heightCm ?? 170.0,
              age: _profile?.age ?? 25,
              gender: _profile?.gender ?? 'F',
            )
            .round();

        return InkWell(
          onTap: _saving ? null : () => _selectActivity(activity),
          borderRadius: BorderRadius.circular(AppRadii.banner),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                const Icon(
                  Icons.directions_run,
                  color: AppColors.green,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activity.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkGreen,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '$sampleKcal kcal',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.activityAmber,
                            ),
                          ),
                          const Text(
                            ' / 30 min',
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const AppSearchResultChevron(),
              ],
            ),
          ),
        );
      },
    );
  }
}
