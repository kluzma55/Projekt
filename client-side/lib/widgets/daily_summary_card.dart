import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'daily_progress_rings.dart';
import 'primitives/app_equal_row.dart';

/// Swipeable daily summary card showing Intake (food, fluids, macros) on page 0
/// and Expenditure (basal metabolism + activities) on page 1.
///
/// Reuses [IntakeRingsWidget] and [ExpenditureRingWidget] and adapts its height
/// dynamically across device sizes and text scaling factors. Used on both
/// [TodayScreen] and [DiaryMainScreen].
class DailySummaryCard extends StatefulWidget {
  final PageController? pageController;
  final int currentPage;
  final ValueChanged<int>? onPageChanged;

  final double eatenKcal;
  final double goalIntakeKcal;
  final double waterLiters;
  final double otherDrinksLiters;
  final double goalLiters;

  final double proteinGrams;
  final double proteinGoal;
  final double carbsGrams;
  final double carbsGoal;
  final double fatGrams;
  final double fatGoal;

  final double basalKcal;
  final double activityKcal;
  final double goalExpenditureKcal;

  const DailySummaryCard({
    super.key,
    this.pageController,
    required this.currentPage,
    this.onPageChanged,
    required this.eatenKcal,
    required this.goalIntakeKcal,
    required this.waterLiters,
    required this.otherDrinksLiters,
    required this.goalLiters,
    required this.proteinGrams,
    required this.proteinGoal,
    required this.carbsGrams,
    required this.carbsGoal,
    required this.fatGrams,
    required this.fatGoal,
    required this.basalKcal,
    required this.activityKcal,
    required this.goalExpenditureKcal,
  });

  @override
  State<DailySummaryCard> createState() => _DailySummaryCardState();
}

class _DailySummaryCardState extends State<DailySummaryCard> {
  PageController? _ownedController;
  final List<double> _cardPageHeights = [205.0, 205.0];

  PageController get _effectiveController =>
      widget.pageController ?? (_ownedController ??= PageController());

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  void _animateToPage(int index) {
    _effectiveController.animateToPage(
      index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

  void _updatePageHeight(int pageIndex, double height) {
    if ((_cardPageHeights[pageIndex] - height).abs() > 0.5 && mounted) {
      setState(() => _cardPageHeights[pageIndex] = height);
    }
  }

  @override
  Widget build(BuildContext context) {
    final safePage = widget.currentPage.clamp(0, 1);
    final sharedCardHeight = math.max(_cardPageHeights[0], _cardPageHeights[1]);

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        return Container(
          decoration: BoxDecoration(
            color: AppColors.lightGreen,
            borderRadius: BorderRadius.circular(AppRadii.card),
          ),
          child: Stack(
            children: [
              // Pre-measure both card pages offstage so neither page's first
              // swipe can alter the shared height and shift widgets below.
              _buildOffstageProbe(0, contentWidth, _buildIntakeCardContent()),
              _buildOffstageProbe(
                1,
                contentWidth,
                _buildExpenditureCardContent(includeKeys: false),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: sharedCardHeight,
                    child: ClipRect(
                      child: PageView(
                        controller: _effectiveController,
                        onPageChanged: widget.onPageChanged,
                        children: [
                          _wrapPageViewport(_buildIntakeCardContent()),
                          _wrapPageViewport(
                            _buildExpenditureCardContent(includeKeys: true),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Page indicator dots at the bottom of the card.
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(2, (index) {
                        final isActive = safePage == index;
                        return GestureDetector(
                          onTap: () => _animateToPage(index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isActive
                                  ? AppColors.green
                                  : AppColors.green.withValues(alpha: 0.28),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOffstageProbe(int pageIndex, double width, Widget child) {
    return Offstage(
      offstage: true,
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: UnconstrainedBox(
            constrainedAxis: Axis.horizontal,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: width,
              child: _HeightReporter(
                onHeightChanged: (height) => _updatePageHeight(pageIndex, height),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wrapPageViewport(Widget child) {
    return OverflowBox(
      minHeight: 0,
      maxHeight: double.infinity,
      alignment: Alignment.topCenter,
      child: child,
    );
  }

  Widget _buildRingsSummaryRow({
    required Widget ring,
    required List<Widget> details,
  }) {
    return AppEqualRow(
      gap: 16,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: ring,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: details,
          ),
        ),
      ],
    );
  }

  /// Page 0: Daily intake (calories, fluids, macronutrients).
  Widget _buildIntakeCardContent() {
    final waterMl = (widget.waterLiters * 1000).round();
    final otherDrinksMl = (widget.otherDrinksLiters * 1000).round();
    final totalDrinksMl = waterMl + otherDrinksMl;
    final goalDrinksMl = (widget.goalLiters * 1000).round();

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildRingsSummaryRow(
            ring: IntakeRingsWidget(
              eatenKcal: widget.eatenKcal,
              goalKcal: widget.goalIntakeKcal,
              waterLiters: widget.waterLiters,
              otherDrinksLiters: widget.otherDrinksLiters,
              goalLiters: widget.goalLiters,
            ),
            details: [
              const Text(
                'Snědeno',
                style: TextStyle(fontSize: 13, color: AppColors.summaryMuted),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: RichText(
                  maxLines: 1,
                  text: TextSpan(
                    style: const TextStyle(color: AppColors.summaryText),
                    children: [
                      TextSpan(
                        text: '${widget.eatenKcal.round()} ',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextSpan(
                        text: '/ ${widget.goalIntakeKcal.round()} kcal',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Tekutiny',
                style: TextStyle(fontSize: 13, color: AppColors.summaryMuted),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: RichText(
                  maxLines: 1,
                  text: TextSpan(
                    style: const TextStyle(color: AppColors.summaryText),
                    children: [
                      TextSpan(
                        text: '$totalDrinksMl ',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextSpan(
                        text: '/ $goalDrinksMl ml',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _LegendDot(
                      color: AppColors.waterBlue,
                      text: 'voda $waterMl ml',
                    ),
                    const SizedBox(height: 2),
                    _LegendDot(
                      color: AppColors.lightBlue,
                      text: 'ostatní $otherDrinksMl ml',
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AppEqualRow(
            gap: AppSpacing.itemGap,
            children: [
              _MacroBar(
                label: 'Bílkoviny',
                current: widget.proteinGrams,
                goal: widget.proteinGoal,
                color: AppColors.green,
              ),
              _MacroBar(
                label: 'Sacharidy',
                current: widget.carbsGrams,
                goal: widget.carbsGoal,
                color: AppColors.activityAmber,
              ),
              _MacroBar(
                label: 'Tuky',
                current: widget.fatGrams,
                goal: widget.fatGoal,
                color: AppColors.macroFat,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Page 1: Daily expenditure (basal metabolism + activities).
  Widget _buildExpenditureCardContent({bool includeKeys = true}) {
    final totalExpenditure = widget.basalKcal + widget.activityKcal;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildRingsSummaryRow(
            ring: ExpenditureRingWidget(
              basalKcal: widget.basalKcal,
              activityKcal: widget.activityKcal,
              goalKcal: widget.goalExpenditureKcal,
            ),
            details: [
              const Text(
                'Celkový výdej',
                style: TextStyle(fontSize: 13, color: AppColors.summaryMuted),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${totalExpenditure.round()} kcal',
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.summaryText,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Denní cíl',
                style: TextStyle(fontSize: 13, color: AppColors.summaryMuted),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${widget.goalExpenditureKcal.round()} kcal',
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.summaryText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          AppEqualRow(
            gap: AppSpacing.itemGap,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _LegendDot(
                    color: AppColors.activityAmber,
                    text: 'Bazální metabolismus',
                    trailing: InkWell(
                      key: includeKeys
                          ? const ValueKey('basal_metabolism_info_button')
                          : null,
                      onTap: () => _showBasalInfoDialog(context),
                      customBorder: const CircleBorder(),
                      child: const Padding(
                        padding: EdgeInsets.all(2),
                        child: Icon(
                          Icons.info_outline,
                          size: 14,
                          color: AppColors.muted,
                          semanticLabel: 'Informace o bazálním metabolismu',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${widget.basalKcal.round()} kcal',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.activityAmber,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const _LegendDot(
                    color: AppColors.activityRed,
                    text: 'Aktivity',
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${widget.activityKcal.round()} kcal',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.activityRed,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showBasalInfoDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (dialogContext) => Dialog(
        backgroundColor: AppColors.background,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.dialog),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(
                        color: AppColors.activitySoftAmber,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.info_outline,
                        size: 18,
                        color: AppColors.activityAmber,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.itemGap),
                    const Expanded(
                      child: Text(
                        'Bazální metabolismus',
                        style: AppTextStyles.cardTitle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.itemGap),
                const Text(
                  'Bazální metabolismus je počítán podle hmotnosti, výšky, '
                  'pohlaví a věku. Tyto metriky můžete změnit v profilu.',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.darkGreen,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                ElevatedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: AppColors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.button),
                    ),
                  ),
                  child: const Text(
                    'Rozumím',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String text;
  final Widget? trailing;

  const _LegendDot({
    required this.color,
    required this.text,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              maxLines: 1,
              style: const TextStyle(fontSize: 11, color: AppColors.summaryMuted),
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 4),
          trailing!,
        ],
      ],
    );
  }
}

class _MacroBar extends StatelessWidget {
  final String label;
  final double current;
  final double goal;
  final Color color;

  const _MacroBar({
    required this.label,
    required this.current,
    required this.goal,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final progress = goal > 0 ? (current / goal).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.summaryMuted),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: RichText(
            maxLines: 1,
            text: TextSpan(
              style: const TextStyle(fontSize: 11, color: AppColors.summaryText),
              children: [
                TextSpan(
                  text: '${current.round()}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                TextSpan(
                  text: ' / ${goal.round()} g',
                  style: const TextStyle(color: AppColors.summaryGoalMuted),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 4,
            backgroundColor: AppColors.progressTrack,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _HeightReporter extends StatefulWidget {
  final ValueChanged<double> onHeightChanged;
  final Widget child;

  const _HeightReporter({
    required this.onHeightChanged,
    required this.child,
  });

  @override
  State<_HeightReporter> createState() => _HeightReporterState();
}

class _HeightReporterState extends State<_HeightReporter> {
  double? _lastHeight;

  void _scheduleReport() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final height = context.size?.height;
      if (height == null) return;
      if (_lastHeight == null || (height - _lastHeight!).abs() > 0.5) {
        _lastHeight = height;
        widget.onHeightChanged(height);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _scheduleReport();
  }

  @override
  void didUpdateWidget(covariant _HeightReporter oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleReport();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
