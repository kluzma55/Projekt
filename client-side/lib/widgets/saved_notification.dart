import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Shows a universal confirmation banner that slides up from the bottom edge
/// whenever an entry or setting is saved (food, activity, water, weight, etc.).
///
/// Call this on the destination screen (e.g. right after `Navigator.push`
/// returns a saved result) so the banner is not obscured by pinned bottom
/// buttons and slides cleanly above any bottom navigation bar.
///
/// ## Usage example
///
/// ```dart
/// final saved = await Navigator.push<DiaryEntry>(...);
/// if (saved != null && context.mounted) {
///   showSavedNotification(context, 'Jídlo bylo zapsáno do deníku.');
/// }
///
/// // Custom duration (defaults to 2.5 seconds):
/// showSavedNotification(
///   context,
///   'Aktivita byla zapsána do deníku.',
///   duration: const Duration(seconds: 4),
/// );
/// ```
void showSavedNotification(
  BuildContext context,
  String message, {
  Duration duration = const Duration(milliseconds: 2500),
}) => _showNotification(
  context,
  message,
  duration: duration,
  color: AppColors.green,
  icon: Icons.check_circle_outline,
);

void showErrorNotification(BuildContext context, String message) =>
    _showNotification(
      context,
      message,
      duration: const Duration(milliseconds: 2500),
      color: Theme.of(context).colorScheme.error,
      icon: Icons.error_outline,
    );

void _showNotification(
  BuildContext context,
  String message, {
  required Duration duration,
  required Color color,
  required IconData icon,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.fixed,
        backgroundColor: color,
        duration: duration,
        content: Row(
          children: [
            Icon(icon, color: AppColors.white, size: 21),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: AppColors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}
