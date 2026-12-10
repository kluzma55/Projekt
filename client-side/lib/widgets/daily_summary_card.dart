import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'daily_progress_rings.dart';
import 'primitives/app_equal_row.dart';

/// Swipeable daily summary carousel showing Intake (food, fluids, macros) on
/// page 0 and Expenditure (basal metabolism + activities) on page 1, with an
/// edge peek of the adjacent card.
///
/// Reuses [IntakeRingsWidget] and [ExpenditureRingWidget] and adapts its height
/// and card width dynamically across device sizes and text scaling factors.
/// Used on both [TodayScreen] and [DiaryMainScreen].
class DailySummaryCard extends StatefulWidget {
  final PageController? pageController;
  final int currentPage;
  final ValueChanged<int>? onPageChanged;
  final double horizontalInset;
  final double cardGap;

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
    this.horizontalInset = AppSpacing.pageHorizontal,
    this.cardGap = 8.0,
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
  double? _ownedViewportFraction;
  final List<double> _cardPageHeights = [264.0, 264.0];
  final List<bool> _measuredPages = [false, false];

  PageController _resolveController(double targetFraction, int safePage) {
    if (widget.pageController != null) {
      return widget.pageController!;
    }
    if (_ownedController == null) {
      _ownedViewportFraction = targetFraction;
      _ownedController = PageController(
        initialPage: safePage,
        viewportFraction: targetFraction,
      );
      return _ownedController!;
    }
    if ((_ownedViewportFraction! - targetFraction).abs() > 0.002) {
      final oldController = _ownedController!;
      _ownedViewportFraction = targetFraction;
      _ownedController = PageController(
        initialPage: safePage,
        viewportFraction: targetFraction,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        oldController.dispose();
      });
    }
    return _ownedController!;
  }

  @override
  void didUpdateWidget(covariant DailySummaryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentPage != oldWidget.currentPage) {
      final controller = widget.pageController ?? _ownedController;
      if (controller != null && controller.hasClients) {
        final target = widget.currentPage.clamp(0, 1);
        final current =
            controller.page?.round() ?? controller.initialPage;
        if (current != target) {
          controller.animateToPage(
            target,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOut,
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  void _animateToPage(int index) {
    final controller = widget.pageController ?? _ownedController;
    if (controller == null || !controller.hasClients) return;
    controller.animateToPage(
      index.clamp(0, 1),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

  void _updatePageHeight(int pageIndex, double height) {
    final needsUpdate = !_measuredPages[pageIndex] ||
        (_cardPageHeights[pageIndex] - height).abs() > 0.5;
    if (needsUpdate && mounted) {
      setState(() {
        _measuredPages[pageIndex] = true;
        _cardPageHeights[pageIndex] = height;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final safePage = widget.currentPage.clamp(0, 1);
    final sharedCardHeight = math.max(_cardPageHeights[0], _cardPageHeights[1]);

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final inset = widget.horizontalInset;
        final gap = widget.cardGap;
        final canPeek = availableWidth > inset * 2 + gap * 2;
        final cardWidth = math.max(1.0, availableWidth - inset * 2);
        final itemWidth = canPeek ? cardWidth + gap : availableWidth;
        final targetFraction = canPeek
            ? (itemWidth / availableWidth).clamp(0.5, 1.0)
            : 1.0;

        final controller = _resolveController(targetFraction, safePage);
        final horizontalItemPadding = canPeek ? gap / 2 : inset;
        final resolvedCardHeight =
            (_measuredPages[0] && _measuredPages[1]) ? sharedCardHeight : null;

        return Stack(
          children: [
            // Pre-measure both card pages offstage so neither page's first
            // swipe can alter the shared height and shift widgets below.
            _buildOffstageProbe(
              0,
              cardWidth,
              _buildCardShell(
                activePage: safePage,
                child: _buildIntakeCardContent(cardWidth),
              ),
            ),
            _buildOffstageProbe(
              1,
              cardWidth,
              _buildCardShell(
                activePage: safePage,
                child: _buildExpenditureCardContent(
                  cardWidth,
                  includeKeys: false,
                ),
              ),
            ),
            SizedBox(
              height: sharedCardHeight,
              child: PageView(
                controller: controller,
                onPageChanged: widget.onPageChanged,
                children: [
                  _buildCarouselPage(
                    pageIndex: 0,
                    activePage: safePage,
                    horizontalPadding: horizontalItemPadding,
                    targetHeight: resolvedCardHeight,
                    child: _buildIntakeCardContent(
                      cardWidth,
                      fillHeight: resolvedCardHeight != null,
                    ),
                  ),
                  _buildCarouselPage(
                    pageIndex: 1,
                    activePage: safePage,
                    horizontalPadding: horizontalItemPadding,
                    targetHeight: resolvedCardHeight,
                    child: _buildExpenditureCardContent(
                      cardWidth,
                      includeKeys: true,
                      fillHeight: resolvedCardHeight != null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCarouselPage({
    required int pageIndex,
    required int activePage,
    required double horizontalPadding,
    double? targetHeight,
    required Widget child,
  }) {
    final isActive = pageIndex == activePage;
    final card = _buildCardShell(
      activePage: activePage,
      targetHeight: targetHeight,
      child: child,
    );

    final boundedCard = ClipRect(
      child: OverflowBox(
        minHeight: 0,
        maxHeight: double.infinity,
        alignment: Alignment.topCenter,
        child: card,
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: isActive
          ? boundedCard
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _animateToPage(pageIndex),
              child: AbsorbPointer(
                child: ExcludeSemantics(child: boundedCard),
              ),
            ),
    );
  }

  Widget _buildCardShell({
    required int activePage,
    double? targetHeight,
    required Widget child,
  }) {
    final card = Container(
      decoration: BoxDecoration(
        color: AppColors.lightGreen,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        mainAxisSize: targetHeight != null ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (targetHeight != null) Expanded(child: child) else child,
          _buildDotsRow(activePage),
        ],
      ),
    );

    if (targetHeight == null) return card;
    return IntrinsicHeight(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: targetHeight),
        child: card,
      ),
    );
  }

  Widget _buildDotsRow(int activePage) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(2, (index) {
        final isActive = activePage == index;
        return GestureDetector(
          onTap: () => _animateToPage(index),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 8.5,
              height: 8.5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isActive
                    ? AppColors.green
                    : AppColors.green.withValues(alpha: 0.28),
              ),
            ),
          ),
        );
      }),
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

  Widget _buildCardTitle(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          maxLines: 1,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.darkGreen,
            height: 1.15,
          ),
        ),
      ),
    );
  }

  Widget _buildRingsSummaryRow({
    required double cardWidth,
    required Widget ring,
    required List<Widget> details,
  }) {
    final maxRingWidth = math.max(88.0, cardWidth * 0.38);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxRingWidth),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: ring,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: details,
          ),
        ),
      ],
    );
  }

  Widget _buildMetricValueRichText({
    required String value,
    required String suffix,
  }) {
    final rowHeight = MediaQuery.textScalerOf(context).scale(28.0);

    return SizedBox(
      height: rowHeight,
      child: Align(
        alignment: Alignment.centerLeft,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: RichText(
            maxLines: 1,
            text: TextSpan(
              style: const TextStyle(color: AppColors.summaryText),
              children: [
                TextSpan(
                  text: '$value ',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
                TextSpan(
                  text: suffix,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.summaryMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMetricDivider() {
    return SizedBox(
      height: 14,
      width: double.infinity,
      child: CustomPaint(
        painter: _PixelSnappedDividerPainter(
          color: AppColors.darkGreen.withValues(alpha: 0.12),
        ),
      ),
    );
  }

  /// Page 0: Daily intake (calories, fluids, macronutrients).
  Widget _buildIntakeCardContent(
    double cardWidth, {
    bool fillHeight = false,
  }) {
    final waterMl = (widget.waterLiters * 1000).round();
    final otherDrinksMl = (widget.otherDrinksLiters * 1000).round();
    final totalDrinksMl = waterMl + otherDrinksMl;
    final goalDrinksMl = (widget.goalLiters * 1000).round();

    return Column(
      mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCardTitle('Můj denní příjem'),
        const SizedBox(height: 12),
        _buildRingsSummaryRow(
          cardWidth: cardWidth,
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
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.summaryMuted,
              ),
            ),
            _buildMetricValueRichText(
              value: '${widget.eatenKcal.round()}',
              suffix: '/ ${widget.goalIntakeKcal.round()} kcal',
            ),
            _buildMetricDivider(),
            const Text(
              'Tekutiny',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.summaryMuted,
              ),
            ),
            _buildMetricValueRichText(
              value: '$totalDrinksMl',
              suffix: '/ $goalDrinksMl ml',
            ),
            const SizedBox(height: 3),
            Wrap(
              spacing: 10,
              runSpacing: 2,
              children: [
                _LegendDot(
                  color: AppColors.waterBlue,
                  text: 'voda $waterMl ml',
                ),
                _LegendDot(
                  color: AppColors.lightBlue,
                  text: 'ostatní $otherDrinksMl ml',
                ),
              ],
            ),
          ],
        ),
        if (fillHeight) const Spacer() else const SizedBox(height: 10),
        AppEqualRow(
          gap: AppSpacing.smallGap,
          children: [
            _MacroBar(
              label: 'Bílkoviny',
              current: widget.proteinGrams,
              goal: widget.proteinGoal,
              color: AppColors.macroProtein,
              overColor: AppColors.macroProteinOver,
            ),
            _MacroBar(
              label: 'Sacharidy',
              current: widget.carbsGrams,
              goal: widget.carbsGoal,
              color: AppColors.macroCarbs,
              overColor: AppColors.macroCarbsOver,
            ),
            _MacroBar(
              label: 'Tuky',
              current: widget.fatGrams,
              goal: widget.fatGoal,
              color: AppColors.macroFat,
              overColor: AppColors.macroFatOver,
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  /// Page 1: Daily expenditure (basal metabolism + activities).
  Widget _buildExpenditureCardContent(
    double cardWidth, {
    bool includeKeys = true,
    bool fillHeight = false,
  }) {
    final totalExpenditure = widget.basalKcal + widget.activityKcal;
    final legendRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: Column(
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
                    padding: EdgeInsets.symmetric(horizontal: 2),
                    child: Icon(
                      Icons.info_outline,
                      size: 15,
                      color: AppColors.summaryMuted,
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
        ),
        const SizedBox(width: AppSpacing.smallGap),
        Expanded(
          flex: 2,
          child: Column(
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
        ),
      ],
    );

    return Column(
      mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCardTitle('Můj denní výdej'),
        const SizedBox(height: 12),
        _buildRingsSummaryRow(
          cardWidth: cardWidth,
          ring: ExpenditureRingWidget(
            basalKcal: widget.basalKcal,
            activityKcal: widget.activityKcal,
            goalKcal: widget.goalExpenditureKcal,
          ),
          details: [
            const Text(
              'Celkový výdej',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.summaryMuted,
              ),
            ),
            _buildMetricValueRichText(
              value: '${totalExpenditure.round()}',
              suffix: 'kcal',
            ),
            _buildMetricDivider(),
            const Text(
              'Denní cíl',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.summaryMuted,
              ),
            ),
            _buildMetricValueRichText(
              value: '${widget.goalExpenditureKcal.round()}',
              suffix: 'kcal',
            ),
          ],
        ),
        if (fillHeight) ...[
          const Spacer(),
          legendRow,
          const Spacer(),
        ] else ...[
          const SizedBox(height: 3),
          legendRow,
          const SizedBox(height: 3),
        ],
      ],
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
          child: SizedBox(
            height: MediaQuery.textScalerOf(context).scale(16.0),
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1.0,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  text,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.summaryMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 2),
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
  final Color overColor;

  const _MacroBar({
    required this.label,
    required this.current,
    required this.goal,
    required this.color,
    required this.overColor,
  });

  @override
  Widget build(BuildContext context) {
    final macroProgress = IntakeRingsWidget.computeCalorieProgress(
      eatenKcal: current,
      goalKcal: goal,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(16.0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: RichText(
                maxLines: 1,
                text: TextSpan(
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.summaryText,
                  ),
                  children: [
                    TextSpan(
                      text: '$label ',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: overColor,
                      ),
                    ),
                    TextSpan(
                      text: '${current.round()}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(
                      text: '/${goal.round()} g',
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        color: AppColors.summaryGoalMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Stack(
            children: [
              LinearProgressIndicator(
                value: macroProgress.baseProgress,
                minHeight: 5.0,
                backgroundColor: AppColors.progressTrack,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
              if (macroProgress.overProgress > 0)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _LinearOverGoalStripePainter(
                      overProgress: macroProgress.overProgress,
                      stripeColor: overColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Paints slanted over-goal stripes over `[0..overProgress]` inside a linear
/// progress bar, strictly clipped within the rounded bar segment.
class _LinearOverGoalStripePainter extends CustomPainter {
  final double overProgress;
  final Color stripeColor;

  const _LinearOverGoalStripePainter({
    required this.overProgress,
    required this.stripeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final clamped = overProgress.clamp(0.0, 1.0);
    if (clamped <= 0 || size.width <= 0 || size.height <= 0) return;

    final overWidth = size.width * clamped;
    final clipRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, overWidth, size.height),
      Radius.circular(size.height / 2),
    );

    canvas.save();
    canvas.clipRRect(clipRRect);

    final stripePaint = Paint()
      ..color = stripeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.butt;

    const stepX = 6.5;
    const slantDx = 5.0;
    for (double x = -slantDx; x <= overWidth + slantDx; x += stepX) {
      canvas.drawLine(
        Offset(x, size.height + 2),
        Offset(x + slantDx, -2),
        stripePaint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LinearOverGoalStripePainter oldDelegate) =>
      oldDelegate.overProgress != overProgress ||
      oldDelegate.stripeColor != stripeColor;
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

class _PixelSnappedDividerPainter extends CustomPainter {
  final Color color;

  const _PixelSnappedDividerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // Align the 1dp divider to exact device pixels so fractional parent offsets
    // never smear a low-alpha line across extra rows.
    final matrix = canvas.getTransform();
    final scaleY = matrix[5].abs();
    final translateY = matrix[13];
    if (scaleY <= 0) return;

    final physicalThickness = math.max(1.0, scaleY.roundToDouble());
    final physicalCenterY = translateY + (size.height / 2) * scaleY;
    final snappedTop =
        (physicalCenterY - physicalThickness / 2).roundToDouble();
    final localTop = (snappedTop - translateY) / scaleY;
    final localHeight = physicalThickness / scaleY;

    canvas.drawRect(
      Rect.fromLTWH(0, localTop, size.width, localHeight),
      Paint()
        ..color = color
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(covariant _PixelSnappedDividerPainter oldDelegate) =>
      oldDelegate.color != color;
}
