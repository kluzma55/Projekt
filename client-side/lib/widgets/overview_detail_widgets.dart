import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'overview_stat_widgets.dart';
import 'primitives/app_card.dart';

abstract class OverviewDialogLayout {
  static const inset = EdgeInsets.all(AppSpacing.pageVertical);
  static const content = EdgeInsets.fromLTRB(
    AppSpacing.cardPadding,
    0,
    AppSpacing.cardPadding,
    AppSpacing.cardPadding,
  );
  static const header = EdgeInsets.fromLTRB(
    AppSpacing.cardPadding,
    AppSpacing.smallGap,
    AppSpacing.smallGap,
    0,
  );
}

class OverviewDialogHeader extends StatelessWidget {
  const OverviewDialogHeader({
    super.key,
    required this.title,
    required this.onClose,
  });

  final String title;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(title, style: AppTextStyles.sectionTitle)),
      IconButton(
        tooltip: 'Zavřít',
        color: AppColors.green,
        onPressed: onClose,
        icon: const Icon(Icons.close),
      ),
    ],
  );
}

class OverviewDetailDialog extends StatelessWidget {
  const OverviewDetailDialog({
    super.key,
    required this.title,
    required this.onClose,
    required this.child,
    this.maxWidth = 360,
  });

  final String title;
  final VoidCallback? onClose;
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: OverviewDialogLayout.inset,
    constraints: BoxConstraints(maxWidth: maxWidth),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: OverviewDialogLayout.header,
          child: OverviewDialogHeader(title: title, onClose: onClose),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: OverviewDialogLayout.content,
            child: child,
          ),
        ),
      ],
    ),
  );
}

typedef OverviewDailyRow = ({DateTime date, bool future, List<double?> values});

class OverviewDailyTable extends StatelessWidget {
  const OverviewDailyTable({
    super.key,
    required this.headings,
    required this.days,
    this.formatValue,
  });

  final List<String> headings;
  final List<OverviewDailyRow> days;
  final String Function(int column, double value)? formatValue;

  @override
  Widget build(BuildContext context) {
    final headingStyle = AppTextStyles.fieldLabel.copyWith(
      fontWeight: FontWeight.w700,
    );
    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: const TableBorder(
        horizontalInside: BorderSide(color: AppColors.border),
      ),
      children: [
        TableRow(
          children: [
            _cell('Den', headingStyle),
            for (final heading in headings)
              _cell(heading, headingStyle, numeric: true),
          ],
        ),
        for (final day in days)
          TableRow(
            children: [
              _cell(
                '${day.date.day}. ${day.date.month}.${day.future ? '\nBudoucí den' : ''}',
                day.future ? AppTextStyles.caption : AppTextStyles.bodyMuted,
              ),
              for (final (column, value) in day.values.indexed)
                _cell(
                  value == null
                      ? '—'
                      : formatValue?.call(column, value) ??
                            formatOverviewNumber(value),
                  day.future ? AppTextStyles.caption : AppTextStyles.body,
                  numeric: true,
                ),
            ],
          ),
      ],
    );
  }

  Widget _cell(String text, TextStyle style, {bool numeric = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
    child: Text(
      text,
      style: style,
      textAlign: numeric ? TextAlign.end : TextAlign.start,
    ),
  );
}

class OverviewAverageCard extends StatelessWidget {
  const OverviewAverageCard({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    this.formattedValue,
  });

  final String label;
  final double? value;
  final String unit;
  final String? formattedValue;

  @override
  Widget build(BuildContext context) => AppCard(
    backgroundColor: AppColors.lightGreen,
    padding: const EdgeInsets.all(AppSpacing.smallGap),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.caption),
        Text(
          formattedValue ??
              (value == null ? '—' : '${formatOverviewNumber(value!)} $unit'),
          style: AppTextStyles.fieldLabel,
        ),
      ],
    ),
  );
}
