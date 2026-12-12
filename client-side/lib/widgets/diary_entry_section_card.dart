import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'primitives/app_card.dart';
import 'primitives/app_search_states.dart';
import 'primitives/app_swipe_to_delete.dart';

/// Display data for a single row inside [DiaryCollapsibleSectionCard] or
/// [DiaryStickySection].
class DiaryEntryItemData {
  final String title;
  final String subtitle;
  final String kcalText;
  final String unitLabel;
  final Color kcalColor;
  final Color? backgroundColor;
  final IconData? leadingIcon;
  final Color? iconBgColor;
  final Color? iconColor;
  final IconData? leadingActionIcon;
  final Color? leadingActionIconColor;
  final double leadingActionIconSize;
  final double leadingActionGap;
  final IconData? inlineBadgeIcon;
  final Color? inlineBadgeColor;
  final String? inlineBadgeLabel;
  final IconData? trailingIcon;
  final Color? trailingIconColor;
  final VoidCallback? onTap;
  final Key? titleWarningKey;
  final VoidCallback? onTitleWarningTap;
  final String? titleWarningSemanticLabel;
  final Key? dismissKey;
  final ConfirmDismissCallback? confirmDismiss;
  final VoidCallback? onDismissed;

  const DiaryEntryItemData({
    required this.title,
    required this.subtitle,
    required this.kcalText,
    this.unitLabel = 'kcal',
    this.kcalColor = AppColors.green,
    this.backgroundColor,
    this.leadingIcon,
    this.iconBgColor,
    this.iconColor,
    this.leadingActionIcon,
    this.leadingActionIconColor,
    this.leadingActionIconSize = 14.0,
    this.leadingActionGap = 6.0,
    this.inlineBadgeIcon,
    this.inlineBadgeColor,
    this.inlineBadgeLabel,
    this.trailingIcon,
    this.trailingIconColor,
    this.onTap,
    this.titleWarningKey,
    this.onTitleWarningTap,
    this.titleWarningSemanticLabel,
    this.dismissKey,
    this.confirmDismiss,
    this.onDismissed,
  });
}

/// Reusable sticky-header sliver section for diary categories (e.g., "Snídaně",
/// "Oběd", "Aktivity").
///
/// Renders a flat pinned header with a vertical accent bar, section title, and
/// calorie total above rounded entry rows separated by [rowGap].
class DiaryStickySection extends StatelessWidget {
  final String title;
  final String totalKcalText;
  final Color accentColor;
  final Color headerBackgroundColor;
  final List<DiaryEntryItemData> items;
  final EdgeInsetsGeometry horizontalPadding;
  final double rowBorderRadius;
  final double rowGap;
  final double bottomSpacing;
  final double rowHorizontalPaddingLeft;
  final double rowHorizontalPaddingRight;

  const DiaryStickySection({
    super.key,
    required this.title,
    required this.totalKcalText,
    this.accentColor = AppColors.green,
    this.headerBackgroundColor = AppColors.background,
    required this.items,
    this.horizontalPadding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.pageHorizontal,
    ),
    this.rowBorderRadius = 10.0,
    this.rowGap = 4.0,
    this.bottomSpacing = 8.0,
    this.rowHorizontalPaddingLeft = 10.0,
    this.rowHorizontalPaddingRight = 10.0,
  });

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final headerExtent = math.max(36.0, textScaler.scale(20.0) + 16.0);
    final barHeight = math.max(18.0, textScaler.scale(15.0));

    return SliverMainAxisGroup(
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _DiaryStickyHeaderDelegate(
            title: title,
            totalKcalText: totalKcalText,
            accentColor: accentColor,
            backgroundColor: headerBackgroundColor,
            // Match the entry row's right inner padding so category and entry
            // calorie totals align at their right edges.
            padding: horizontalPadding.add(
              EdgeInsets.only(right: rowHorizontalPaddingRight),
            ),
            extent: headerExtent,
            barHeight: barHeight,
          ),
        ),
        SliverPadding(
          padding: horizontalPadding.add(
            EdgeInsets.only(bottom: bottomSpacing),
          ),
          sliver: SliverList.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => SizedBox(height: rowGap),
            itemBuilder: (_, index) => DiaryEntryRow(
              item: items[index],
              borderRadius: rowBorderRadius,
              padding: EdgeInsets.fromLTRB(
                rowHorizontalPaddingLeft,
                8,
                rowHorizontalPaddingRight,
                8,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DiaryStickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String title;
  final String totalKcalText;
  final Color accentColor;
  final Color backgroundColor;
  final EdgeInsetsGeometry padding;
  final double extent;
  final double barHeight;

  const _DiaryStickyHeaderDelegate({
    required this.title,
    required this.totalKcalText,
    required this.accentColor,
    required this.backgroundColor,
    required this.padding,
    required this.extent,
    required this.barHeight,
  });

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: backgroundColor,
      padding: padding,
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          Container(
            width: 4,
            height: barHeight,
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.smallGap),
          Text(
            '$totalKcalText kcal',
            maxLines: 1,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: accentColor,
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _DiaryStickyHeaderDelegate oldDelegate) {
    return oldDelegate.title != title ||
        oldDelegate.totalKcalText != totalKcalText ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.padding != padding ||
        oldDelegate.extent != extent ||
        oldDelegate.barHeight != barHeight;
  }
}

/// Expandable diary section card (e.g., "Snídaně", "Oběd", "Aktivity").
///
/// Displays a tinted sage header strip with the section title, total calories,
/// and collapse/expand chevron above a divider-separated list of entries.
class DiaryCollapsibleSectionCard extends StatefulWidget {
  final String title;
  final String totalKcalText;
  final Color accentColor;
  final Color headerColor;
  final List<DiaryEntryItemData> items;
  final bool initiallyExpanded;

  const DiaryCollapsibleSectionCard({
    super.key,
    required this.title,
    required this.totalKcalText,
    this.accentColor = AppColors.green,
    this.headerColor = AppColors.sectionHeaderBg,
    required this.items,
    this.initiallyExpanded = true,
  });

  @override
  State<DiaryCollapsibleSectionCard> createState() =>
      _DiaryCollapsibleSectionCardState();
}

class _DiaryCollapsibleSectionCardState
    extends State<DiaryCollapsibleSectionCard> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  void _toggle() {
    setState(() {
      _expanded = !_expanded;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(AppRadii.button),
        border: Border.all(color: AppColors.border, width: 1.0),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.button - 1),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: widget.headerColor,
              child: InkWell(
                onTap: _toggle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.cardPadding,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.smallGap),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${widget.totalKcalText} ',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: widget.accentColor,
                              ),
                            ),
                            const TextSpan(
                              text: 'kcal',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                      ),
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: _expanded ? 0.0 : -0.25,
                        duration: const Duration(milliseconds: 180),
                        child: const Icon(
                          Icons.keyboard_arrow_down,
                          color: AppColors.green,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_expanded && widget.items.isNotEmpty)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < widget.items.length; i++) ...[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: AppColors.border,
                      ),
                    DiaryEntryRow(item: widget.items[i]),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Reusable diary entry row supporting optional leading icon, inline badge
/// (such as a hydration droplet), trailing edit icon, and swipe-to-delete.
class DiaryEntryRow extends StatelessWidget {
  final DiaryEntryItemData item;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  const DiaryEntryRow({
    super.key,
    required this.item,
    this.borderRadius = 0.0,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.cardPadding,
      vertical: 10,
    ),
  });

  @override
  Widget build(BuildContext context) {
    final rowContent = Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (item.leadingActionIcon != null) ...[
            Icon(
              item.leadingActionIcon,
              size: item.leadingActionIconSize,
              color: item.leadingActionIconColor ?? AppColors.summaryMuted,
            ),
            SizedBox(width: item.leadingActionGap),
          ],
          if (item.leadingIcon != null) ...[
            Container(
              width: 21,
              height: 21,
              decoration: BoxDecoration(
                color: item.iconBgColor ?? AppColors.activitySoftAmber,
                shape: BoxShape.circle,
              ),
              child: Icon(
                item.leadingIcon,
                size: 13,
                color: item.iconColor ?? AppColors.activityAmber,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 2,
              children: [
                if (item.onTitleWarningTap == null)
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkGreen,
                    ),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      InkWell(
                        key: item.titleWarningKey,
                        onTap: item.onTitleWarningTap,
                        customBorder: const CircleBorder(),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Icon(
                            Icons.error_outline,
                            size: 15,
                            color: Theme.of(context).colorScheme.error,
                            semanticLabel:
                                item.titleWarningSemanticLabel ??
                                'Potravina byla upravena',
                          ),
                        ),
                      ),
                    ],
                  ),
                if (item.inlineBadgeIcon == null)
                  Text(
                    item.subtitle,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.summaryMuted,
                    ),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          item.subtitle,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.summaryMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        item.inlineBadgeIcon,
                        size: 15,
                        color: item.inlineBadgeColor ?? AppColors.fluidEntryIcon,
                        semanticLabel: item.inlineBadgeLabel,
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.smallGap),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${item.kcalText} ',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: item.kcalColor,
                  ),
                ),
                TextSpan(
                  text: item.unitLabel,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.summaryMuted,
                  ),
                ),
              ],
            ),
            maxLines: 1,
          ),
          if (item.trailingIcon != null) ...[
            const SizedBox(width: 8),
            Icon(
              item.trailingIcon,
              size: 16,
              color: item.trailingIconColor ?? AppColors.summaryMuted,
            ),
          ],
        ],
      ),
    );

    final rowColor = item.backgroundColor ?? AppColors.cardBg;
    final interactiveRow = item.onTap == null
        ? rowContent
        : InkWell(
            onTap: item.onTap,
            child: rowContent,
          );

    final Widget result;
    if (item.dismissKey == null ||
        (item.onDismissed == null && item.confirmDismiss == null)) {
      result = Material(
        color: rowColor,
        child: interactiveRow,
      );
    } else {
      result = AppSwipeToDelete(
        dismissKey: item.dismissKey!,
        backgroundColor: rowColor,
        confirmDismiss: item.confirmDismiss,
        onDismissed: item.onDismissed,
        child: interactiveRow,
      );
    }

    if (borderRadius <= 0) return result;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: result,
    );
  }
}

/// Reusable empty-state card displayed in [DiaryMainScreen] when the selected
/// day contains no entries for the active view (food or activities).
class DiaryEmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const DiaryEmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
      child: AppSearchStatusView(
        icon: icon,
        title: title,
        subtitle: subtitle,
        titleColor: AppColors.darkGreen,
        titleWeight: FontWeight.w600,
      ),
    );
  }
}
