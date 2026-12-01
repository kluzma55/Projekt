import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../app_tokens.dart';

/// Reusable pill-shaped segmented tab switcher.
///
/// Renders [tabs] inside a tinted track ([trackColor]), highlighting the
/// active tab ([selectedIndex]) with [activeColor]. Scales labels cleanly when
/// system font sizes increase.
class AppSegmentedTabs extends StatelessWidget {
  final List<String> tabs;
  final int selectedIndex;
  final ValueChanged<int>? onChanged;
  final bool enabled;
  final Color trackColor;
  final Color activeColor;
  final Color activeTextColor;
  final Color inactiveTextColor;
  final double trackRadius;
  final double tabRadius;
  final EdgeInsetsGeometry tabPadding;

  const AppSegmentedTabs({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    this.onChanged,
    this.enabled = true,
    this.trackColor = AppColors.lightGreen,
    this.activeColor = AppColors.white,
    this.activeTextColor = AppColors.green,
    this.inactiveTextColor = AppColors.muted,
    this.trackRadius = AppRadii.segmentedTrack,
    this.tabRadius = AppRadii.chip,
    this.tabPadding = const EdgeInsets.all(AppSpacing.itemGap),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(trackRadius),
      ),
      child: Row(
        children: [
          for (int i = 0; i < tabs.length; i++)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(tabRadius),
                onTap: !enabled || i == selectedIndex || onChanged == null
                    ? null
                    : () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        onChanged!(i);
                      },
                child: Container(
                  padding: tabPadding,
                  decoration: BoxDecoration(
                    color:
                        i == selectedIndex ? activeColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(tabRadius),
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tabs[i],
                        maxLines: 1,
                        style: TextStyle(
                          color: i == selectedIndex
                              ? activeTextColor
                              : inactiveTextColor,
                          fontWeight: i == selectedIndex
                              ? FontWeight.w500
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
