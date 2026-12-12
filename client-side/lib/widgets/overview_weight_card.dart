import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/in_memory/weight_history.dart';
import '../models/tables/body_measurement.dart';
import '../screens/edit_weight_dialog.dart';
import 'app_colors.dart';
import 'app_tokens.dart';
import 'overview_detail_widgets.dart';
import 'overview_stat_widgets.dart';
import 'primitives/app_card.dart';
import 'primitives/app_equal_row.dart';
import 'saved_notification.dart';
import 'weight_chart.dart';

class OverviewWeightCard extends StatefulWidget {
  const OverviewWeightCard({
    super.key,
    required this.database,
    required this.period,
    required this.start,
    required this.end,
    required this.today,
  });

  final UserDatabase database;
  final WeightPeriod period;
  final DateTime start;
  final DateTime end;
  final DateTime today;

  @override
  State<OverviewWeightCard> createState() => _OverviewWeightCardState();
}

class _OverviewWeightCardState extends State<OverviewWeightCard> {
  late Future<WeightHistory> _history = _loadHistory();

  Future<WeightHistory> _loadHistory() async {
    final result = await widget.database.getWeightHistory();
    return WeightHistory(
      measurements: result.measurements,
      profileWeightKg: result.profile?.weightKg,
      targetWeightKg: result.profile?.targetWeightKg,
    );
  }

  @override
  void didUpdateWidget(OverviewWeightCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.database != oldWidget.database) _history = _loadHistory();
  }

  void _reload() {
    final history = _loadHistory();
    setState(() {
      _history = history;
    });
  }

  void _changed(String message) {
    if (!mounted) return;
    _reload();
    showSavedNotification(context, message);
  }

  Future<void> _add() async {
    final saved = await _editMeasurement(
      context,
      widget.database,
      widget.today,
    );
    if (saved != null) _changed('Hmotnost byla uložena.');
  }

  void _openHistory(WeightHistory history) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _MeasurementList(
        database: widget.database,
        today: widget.today,
        measurements: history.measurements,
        onChanged: _changed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<WeightHistory>(
    future: _history,
    builder: (context, snapshot) {
      final history = snapshot.data;
      return AppCard(
        backgroundColor: AppColors.lightGreen,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.itemGap,
          0,
          AppSpacing.itemGap,
          AppSpacing.itemGap,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Hmotnost', style: OverviewStyles.sectionHeading),
                ),
                _WeightAction(
                  tooltip: 'Přidat hmotnost',
                  onPressed: _add,
                  icon: CupertinoIcons.plus,
                ),
                _WeightAction(
                  tooltip: 'Spravovat měření',
                  onPressed: history == null
                      ? null
                      : () => _openHistory(history),
                  icon: Icons.edit_outlined,
                ),
              ],
            ),
            if (history != null)
              _buildStatistics(history)
            else if (snapshot.hasError)
              Column(
                children: [
                  const Text(
                    'Hmotnost se nepodařilo načíst.',
                    style: AppTextStyles.bodyMuted,
                  ),
                  TextButton(
                    onPressed: _reload,
                    child: const Text('Zkusit znovu'),
                  ),
                ],
              )
            else
              const LinearProgressIndicator(),
          ],
        ),
      );
    },
  );

  Widget _buildStatistics(WeightHistory history) {
    final series = history.series(widget.period, widget.start, widget.end);
    final current = history.currentWeightKg;
    final target = history.targetWeightKg;
    final change = series.changeKg;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: _metric(
                      history.latest == null && current != null
                          ? 'Hmotnost z profilu'
                          : 'Aktuální',
                      current == null ? '—' : '${weightNumber(current)} kg',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sectionLarge),
                  Flexible(
                    child: _metric(
                      'Cíl',
                      target == null
                          ? 'Nenastavena'
                          : '${weightNumber(target)} kg',
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 96,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.smallGap,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      change == null ? '—' : _signedWeight(change),
                      style: AppTextStyles.fieldLabel.copyWith(
                        color: AppColors.green,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.end,
                    ),
                    Text(
                      switch (widget.period) {
                        WeightPeriod.week => 'za týden',
                        WeightPeriod.month => 'za měsíc',
                        WeightPeriod.year => 'za rok',
                      },
                      style: AppTextStyles.caption,
                      textAlign: TextAlign.end,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.smallGap),
        if (series.points.isEmpty)
          Text(
            history.measurements.isEmpty
                ? 'Zatím nemáte žádné měření hmotnosti.'
                : 'V tomto období nemáte žádné měření hmotnosti.',
            style: AppTextStyles.bodyMuted,
          )
        else
          WeightChart(series: series),
      ],
    );
  }

  Widget _metric(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        value,
        style: AppTextStyles.fieldLabel.copyWith(fontWeight: FontWeight.w600),
      ),
      Text(label, style: AppTextStyles.caption),
    ],
  );
}

class _WeightAction extends StatelessWidget {
  const _WeightAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    constraints: const BoxConstraints.tightFor(width: 48, height: 48),
    icon: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: onPressed == null ? AppColors.muted : AppColors.green,
      ),
      child: SizedBox.square(
        dimension: 28,
        child: Icon(icon, size: 16, color: AppColors.white),
      ),
    ),
  );
}

String _signedWeight(double value) {
  final rounded = double.parse(value.toStringAsFixed(2));
  final sign = rounded > 0
      ? '+'
      : rounded < 0
      ? '−'
      : '';
  return '$sign${weightNumber(rounded.abs())} kg';
}

Future<BodyMeasurement?> _editMeasurement(
  BuildContext context,
  UserDatabase database,
  DateTime today, [
  BodyMeasurement? measurement,
]) => showDialog<BodyMeasurement>(
  context: context,
  barrierDismissible: false,
  builder: (_) => EditWeightDialog(
    database: database,
    today: today,
    measurement: measurement,
  ),
);

class _MeasurementList extends StatefulWidget {
  const _MeasurementList({
    required this.database,
    required this.today,
    required this.measurements,
    required this.onChanged,
  });

  final UserDatabase database;
  final DateTime today;
  final List<BodyMeasurement> measurements;
  final ValueChanged<String> onChanged;

  @override
  State<_MeasurementList> createState() => _MeasurementListState();
}

class _MeasurementListState extends State<_MeasurementList> {
  late final _measurements = widget.measurements.toList();
  bool _deleting = false;
  String? _error;

  Future<void> _edit(BodyMeasurement previous) async {
    final saved = await _editMeasurement(
      context,
      widget.database,
      widget.today,
      previous,
    );
    if (saved == null || !mounted) return;
    setState(() {
      _measurements[_measurements.indexOf(previous)] = saved;
      _measurements.sort(WeightHistory.compareMeasurements);
      _error = null;
    });
    widget.onChanged('Hmotnost byla uložena.');
  }

  Future<void> _delete(BodyMeasurement measurement) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        insetPadding: OverviewDialogLayout.inset,
        titlePadding: OverviewDialogLayout.header,
        contentPadding: OverviewDialogLayout.content,
        title: const Text('Smazat měření?', style: AppTextStyles.sectionTitle),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${_dateLabel(measurement)} · ${_weightLabel(measurement)}'),
              const SizedBox(height: AppSpacing.itemGap),
              AppEqualRow(
                gap: AppSpacing.smallGap,
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.green,
                      side: const BorderSide(color: AppColors.green),
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.all(AppSpacing.smallGap),
                    ),
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Zrušit', textAlign: TextAlign.center),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      foregroundColor: AppColors.white,
                      backgroundColor: Theme.of(context).colorScheme.error,
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.all(AppSpacing.smallGap),
                    ),
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Smazat', textAlign: TextAlign.center),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      if (await widget.database.deleteBodyMeasurement(measurement.id!) != 1) {
        throw StateError('The measurement no longer exists');
      }
      if (!mounted) return;
      setState(() => _measurements.remove(measurement));
      widget.onChanged('Měření bylo smazáno.');
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Měření se nepodařilo smazat. Zkuste to znovu.',
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  String _dateLabel(BodyMeasurement measurement) =>
      measurementDateLabel(DateTime.parse(measurement.date));

  String _weightLabel(BodyMeasurement measurement) =>
      '${weightNumber(measurement.weightKg)} kg';

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_deleting,
    child: Dialog(
      insetPadding: OverviewDialogLayout.inset,
      constraints: const BoxConstraints(maxWidth: 420),
      child: Padding(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: OverviewDialogLayout.header,
              child: OverviewDialogHeader(
                title: 'Uložená měření',
                onClose: _deleting ? null : () => Navigator.pop(context),
              ),
            ),
            Flexible(
              child: ListView(
                padding: OverviewDialogLayout.content,
                shrinkWrap: true,
                children: [
                  if (_error case final String error)
                    Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (_measurements.isEmpty)
                    const Text('Zatím nemáte žádné měření hmotnosti.'),
                  for (final measurement in _measurements.reversed)
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _weightLabel(measurement),
                                style: AppTextStyles.fieldLabel.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _dateLabel(measurement),
                                style: AppTextStyles.caption,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Upravit měření',
                          onPressed: _deleting
                              ? null
                              : () => _edit(measurement),
                          icon: Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(
                              color: AppColors.lightGreen,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.edit_outlined,
                              size: 19,
                              color: AppColors.green,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Smazat měření',
                          onPressed: _deleting
                              ? null
                              : () => _delete(measurement),
                          icon: Icon(
                            CupertinoIcons.trash,
                            size: 18,
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
