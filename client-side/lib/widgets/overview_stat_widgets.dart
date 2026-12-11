import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'goal_progress_bar.dart';

abstract class OverviewStyles {
  static const sectionHeading = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.darkGreen,
  );
  static const chartLabel = AppTextStyles.caption;
  static const chartGrid = AppColors.border;
}

mixin OverviewBucketSelection<T extends StatefulWidget> on State<T> {
  int? selectedBucket;
  ExpansibleController? _expansion;

  void toggleBucket(int index) {
    setState(() => selectedBucket = selectedBucket == index ? null : index);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final expansion = ExpansibleController.of(context);
    if (_expansion == expansion) return;
    _expansion?.removeListener(_clearOnCollapse);
    _expansion = expansion;
    expansion.addListener(_clearOnCollapse);
  }

  void _clearOnCollapse() {
    if (!_expansion!.isExpanded && selectedBucket != null) {
      setState(() => selectedBucket = null);
    }
  }

  @override
  void dispose() {
    _expansion?.removeListener(_clearOnCollapse);
    super.dispose();
  }
}

class OverviewYAxisLabel extends StatelessWidget {
  const OverviewYAxisLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => FittedBox(
    alignment: Alignment.centerRight,
    fit: BoxFit.scaleDown,
    child: Text(
      label,
      style: OverviewStyles.chartLabel.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}

String formatOverviewNumber(double value, {int decimals = 0}) {
  final parts = value.toStringAsFixed(decimals).split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '\u00a0',
  );
  final fraction = parts.length == 1
      ? ''
      : parts.last.replaceFirst(RegExp(r'0+$'), '');
  return fraction.isEmpty ? whole : '$whole,$fraction';
}

String _goalDeltaLabel(
  double delta, {
  required int decimals,
  required String unit,
}) {
  if (delta == 0) return 'Cíl dosažen';
  final difference = delta.abs();
  final formatted = formatOverviewNumber(difference, decimals: decimals);
  final amount = formatted == '0'
      ? 'méně než ${decimals == 0 ? '1' : '0,01'}'
      : formatted;
  return '${delta > 0 ? 'Překročeno o' : 'Zbývá'} $amount $unit';
}

class OverviewGoalValue extends StatelessWidget {
  const OverviewGoalValue({
    super.key,
    required this.label,
    required this.value,
    required this.goal,
    this.color,
    this.stripeColor,
    this.unit = 'kcal',
    this.detailDecimals = 2,
    this.secondaryColor,
    this.primaryShare = 1,
    this.summaryLabel,
    this.showMissingGoal = true,
  });

  final String label;
  final double? value;
  final double? goal;
  final Color? color;
  final Color? stripeColor;
  final String unit;
  final int detailDecimals;
  final Color? secondaryColor;
  final double primaryShare;
  final Widget? summaryLabel;
  final bool showMissingGoal;

  @override
  Widget build(BuildContext context) {
    final amount = value;
    final target = goal;
    final isSummary = color != null;
    final decimals = isSummary ? 0 : detailDecimals;
    final amountLabel = amount == null
        ? 'Bez záznamu'
        : '${formatOverviewNumber(amount, decimals: decimals)}'
              '${target == null ? '' : ' / ${formatOverviewNumber(target, decimals: decimals)}'} $unit';
    final fraction = amount == null || target == null ? null : amount / target;
    final delta = amount == null || target == null ? null : amount - target;
    final percent = fraction == null ? null : fraction * 100;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isSummary)
          OverviewStatColumns(
            label: summaryLabel ?? Text(label, style: AppTextStyles.fieldLabel),
            value: amountLabel,
            style: AppTextStyles.fieldLabel,
            crossAxisAlignment: summaryLabel == null
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
          )
        else
          Text('$label: $amountLabel', style: AppTextStyles.fieldLabel),
        if (target == null && showMissingGoal)
          const Text('Cíl není nastavený.', style: AppTextStyles.bodyMuted)
        else if (fraction != null && percent!.isFinite && delta != null) ...[
          if (color != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: GoalProgressBar(
                fraction: fraction,
                color: color!,
                stripeColor: stripeColor!,
                secondaryColor: secondaryColor,
                primaryShare: primaryShare,
              ),
            ),
          if (isSummary)
            OverviewStatColumns(
              label: Text(
                '${formatOverviewNumber(percent, decimals: 1)} % cíle',
                style: AppTextStyles.bodyMuted,
              ),
              value: _goalDeltaLabel(delta, decimals: decimals, unit: unit),
              style: AppTextStyles.bodyMuted,
            )
          else
            Text(
              '${formatOverviewNumber(percent, decimals: 1)} % cíle — '
              '${_goalDeltaLabel(delta, decimals: decimals, unit: unit)}',
              style: AppTextStyles.bodyMuted,
            ),
        ],
      ],
    );
  }
}

class OverviewStatColumns extends StatelessWidget {
  const OverviewStatColumns({
    super.key,
    required this.label,
    required this.value,
    required this.style,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final Widget label;
  final String value;
  final TextStyle style;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: crossAxisAlignment,
    children: [
      Expanded(child: label),
      const SizedBox(width: AppSpacing.smallGap),
      Expanded(
        child: Text(value, style: style, textAlign: TextAlign.end),
      ),
    ],
  );
}

class OverviewLegendItem extends StatelessWidget {
  const OverviewLegendItem({
    super.key,
    required this.label,
    required this.swatch,
  });

  final String label;
  final Widget swatch;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      swatch,
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          label,
          style: OverviewStyles.chartLabel.copyWith(
            color: AppColors.darkGreen,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}

class OverviewLegendDot extends StatelessWidget {
  const OverviewLegendDot(this.color, {super.key});

  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(2),
    ),
    child: const SizedBox.square(dimension: 8),
  );
}
