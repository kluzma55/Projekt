import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Reusable pinned top header used across screens (food search, food detail,
/// activity detail, etc.).
///
/// Place it as the first child of a [Column] above an [Expanded] scrollable
/// body so it stays pinned at the top with a bottom divider.
///
/// ## Usage example
///
/// ```dart
/// // 1. Detail screen with date pill:
/// AppScreenHeader(
///   title: 'Detail jídla',
///   createdAt: selectedDate, // defaults to DateTime.now() if omitted
///   onBack: () => Navigator.of(context).popUntil((r) => r.isFirst),
/// )
///
/// // 2. Search screen without date pill (keeps identical spacing & height):
/// const AppScreenHeader(
///   title: 'Hledat jídlo',
///   showDates: false,
/// )
/// ```
///
/// - [showDates] defaults to `true`. Set it to `false` to hide the green date
///   pill while preserving the exact same header height.
/// - [onBack] defaults to `Navigator.maybePop(context)`. Pass a custom callback
///   if the back button should jump to a specific route (e.g. `popUntil(isFirst)`).
class AppScreenHeader extends StatelessWidget {
  final String title;

  /// The entry creation date shown in the green pill.
  final DateTime? createdAt;

  /// Whether to show the date pill on the right.
  final bool showDates;

  /// Optional custom back callback; defaults to [Navigator.maybePop].
  final VoidCallback? onBack;

  /// Optional widget rendered on the right side of the header (e.g., an
  /// [AppHeaderActionPill]). Overrides [showDates] when provided.
  final Widget? trailing;

  const AppScreenHeader({
    super.key,
    required this.title,
    this.createdAt,
    this.showDates = true,
    this.onBack,
    this.trailing,
  });

  static const _months = [
    'led', 'úno', 'bře', 'dub', 'kvě', 'čvn',
    'čvc', 'srp', 'zář', 'říj', 'lis', 'pro',
  ];

  static String _formatDate(DateTime d) =>
      '${d.day}. ${_months[d.month - 1]} ${d.year}';

  @override
  Widget build(BuildContext context) {
    final cre = createdAt ?? DateTime.now();

    return Container(
      color: AppColors.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 6),
              child: LayoutBuilder(
                builder: (context, constraints) => Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: onBack ?? () => Navigator.maybePop(context),
                      icon: const Icon(Icons.chevron_left, size: 28),
                      color: AppColors.darkGreen,
                      tooltip: 'Zpět',
                      padding: const EdgeInsets.all(4),
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkGreen,
                            height: 1.05,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (trailing != null)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: (constraints.maxWidth * 0.42)
                              .clamp(108.0, 160.0),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: trailing!,
                        ),
                      )
                    else if (showDates)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 140),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: _datePill(_formatDate(cre)),
                        ),
                      )
                    else
                      // Keep identical row height when date pill is hidden.
                      ExcludeSemantics(
                        child: Opacity(
                          opacity: 0,
                          child: _pillHeightPlaceholder(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Divider(
              height: 1,
              thickness: 1,
              color: AppColors.border,
            ),
          ],
        ),
      ),
    );
  }

  static const double _datePillIconSize = 16.0;
  static const TextStyle _datePillTextStyle = TextStyle(
    fontSize: 14,
    color: AppColors.darkGreen,
    fontWeight: FontWeight.bold,
  );

  static Widget _pillHeightPlaceholder() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 0, height: _datePillIconSize),
          Text('', style: _datePillTextStyle),
        ],
      ),
    );
  }

  static Widget _datePill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.lightGreen,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.calendar_month_outlined,
            size: _datePillIconSize,
            color: AppColors.green,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: _datePillTextStyle,
          ),
        ],
      ),
    );
  }
}

/// Pill-shaped action button for the trailing slot of [AppScreenHeader].
class AppHeaderActionPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  const AppHeaderActionPill({
    super.key,
    required this.label,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.lightGreen,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: AppColors.green),
              const SizedBox(width: 6),
              Text(
                label,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.darkGreen,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
