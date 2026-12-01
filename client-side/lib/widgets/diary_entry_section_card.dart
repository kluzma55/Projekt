import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'primitives/app_card.dart';
import 'primitives/app_search_states.dart';
import 'primitives/app_swipe_to_delete.dart';

/// Display data for a single row inside [DiaryCollapsibleSectionCard].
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
  final VoidCallback? onTap;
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
    this.onTap,
    this.dismissKey,
    this.confirmDismiss,
    this.onDismissed,
  });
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
                          color: AppColors.darkGreen,
                          size: 20,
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
                    _DiaryEntryRow(item: widget.items[i]),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _DiaryEntryRow extends StatelessWidget {
  final DiaryEntryItemData item;

  const _DiaryEntryRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final rowContent = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.cardPadding,
        vertical: 10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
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
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGreen,
                  ),
                ),
                Text(
                  item.subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.muted,
                  ),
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
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
            maxLines: 1,
          ),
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

    if (item.dismissKey == null ||
        (item.onDismissed == null && item.confirmDismiss == null)) {
      return Material(
        color: rowColor,
        child: interactiveRow,
      );
    }

    return AppSwipeToDelete(
      dismissKey: item.dismissKey!,
      backgroundColor: rowColor,
      confirmDismiss: item.confirmDismiss,
      onDismissed: item.onDismissed,
      child: interactiveRow,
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
