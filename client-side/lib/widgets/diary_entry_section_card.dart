import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'primitives/app_card.dart';
import 'primitives/app_search_states.dart';

/// Display data for a single row inside [DiaryCollapsibleSectionCard].
class DiaryEntryItemData {
  final String title;
  final String subtitle;
  final String kcalText;
  final String unitLabel;
  final Color kcalColor;
  final IconData? leadingIcon;
  final Color? iconBgColor;
  final Color? iconColor;
  final VoidCallback? onTap;

  const DiaryEntryItemData({
    required this.title,
    required this.subtitle,
    required this.kcalText,
    this.unitLabel = 'kcal',
    this.kcalColor = AppColors.green,
    this.leadingIcon,
    this.iconBgColor,
    this.iconColor,
    this.onTap,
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
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border, width: 1.0),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card - 1),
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
                    horizontal: 18,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 20,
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
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: widget.accentColor,
                              ),
                            ),
                            const TextSpan(
                              text: 'kcal',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                      ),
                      const SizedBox(width: 6),
                      AnimatedRotation(
                        turns: _expanded ? 0.0 : -0.25,
                        duration: const Duration(milliseconds: 180),
                        child: const Icon(
                          Icons.keyboard_arrow_down,
                          color: AppColors.darkGreen,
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
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (item.leadingIcon != null) ...[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: item.iconBgColor ?? AppColors.activitySoftAmber,
                shape: BoxShape.circle,
              ),
              child: Icon(
                item.leadingIcon,
                size: 18,
                color: item.iconColor ?? AppColors.activityAmber,
              ),
            ),
            const SizedBox(width: AppSpacing.itemGap),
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
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGreen,
                  ),
                ),
                Text(
                  item.subtitle,
                  style: const TextStyle(
                    fontSize: 14,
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
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: item.kcalColor,
                  ),
                ),
                TextSpan(
                  text: item.unitLabel,
                  style: const TextStyle(
                    fontSize: 14,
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

    if (item.onTap == null) return rowContent;

    return InkWell(
      onTap: item.onTap,
      child: rowContent,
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
