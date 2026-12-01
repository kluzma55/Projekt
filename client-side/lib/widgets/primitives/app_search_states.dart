import 'package:flutter/material.dart';
import '../app_colors.dart';

/// Formats a Czech search result count label (`1 výsledek`, `2–4 výsledky`, `N výsledků`).
String formatSearchResultCount(int count) {
  if (count == 1) return '1 výsledek';
  if (count >= 2 && count <= 4) return '$count výsledky';
  return '$count výsledků';
}

/// Bold section heading paired with a formatted result count in parentheses.
class AppSearchResultsHeader extends StatelessWidget {
  final String label;
  final int count;

  const AppSearchResultsHeader({
    super.key,
    required this.label,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '$label ',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppColors.darkGreen,
          ),
        ),
        Text(
          '(${formatSearchResultCount(count)})',
          style: const TextStyle(
            fontSize: 15,
            color: AppColors.muted,
          ),
        ),
      ],
    );
  }
}

/// Centered search prompt or empty/no-results visual cue used across search screens.
class AppSearchStatusView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color titleColor;
  final FontWeight titleWeight;

  const AppSearchStatusView({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.titleColor = AppColors.muted,
    this.titleWeight = FontWeight.w500,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: AppColors.muted),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: titleWeight,
                color: titleColor,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.muted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Circular light-green trailing chevron indicator used in search result tiles.
class AppSearchResultChevron extends StatelessWidget {
  const AppSearchResultChevron({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: const BoxDecoration(
        color: AppColors.lightGreen,
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.chevron_right,
        size: 22,
        color: AppColors.green,
      ),
    );
  }
}
