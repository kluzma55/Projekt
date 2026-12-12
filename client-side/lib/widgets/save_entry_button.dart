import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_tokens.dart';

/// Reusable pinned bottom "Zapsat do deníku" action bar.
///
/// Renders a top divider and a full-width dark-green button inside a bottom
/// [SafeArea]. Place it as the last child of a [Column] below an [Expanded]
/// scrollable body so it stays pinned at the bottom of the screen.
///
/// ## Usage example
///
/// ```dart
/// Column(
///   children: [
///     AppScreenHeader(title: 'Detail jídla'),
///     Expanded(child: SingleChildScrollView(child: ...)),
///     SaveEntryButton(
///       onPressed: _save,
///       loading: _saving,
///       errorMessage: _validationError,
///       // label: 'Uložit změny', // optional override
///     ),
///   ],
/// )
/// ```
///
/// - Set [loading] to `true` while an async save is running to disable taps
///   and display a spinner.
/// - Pass [errorMessage] to show a red validation/error message directly above
///   the button.
class SaveEntryButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool loading;
  final String? errorMessage;
  final String label;

  const SaveEntryButton({
    super.key,
    required this.onPressed,
    this.loading = false,
    this.errorMessage,
    this.label = 'Zapsat do deníku',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(
            height: 1,
            thickness: 1,
            color: AppColors.border,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (errorMessage != null) ...[
                    Text(
                      errorMessage!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 13,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                  ],
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: loading ? null : onPressed,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.green,
                        foregroundColor: AppColors.white,
                        disabledBackgroundColor:
                            AppColors.green.withValues(alpha: 0.6),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: loading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: AppColors.white,
                              ),
                            )
                          : Text(
                              label,
                              style: AppTextStyles.primaryButtonLabel,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows a confirmation dialog before deleting a diary entry or saved item.
Future<bool> showDeleteConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Zrušit'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: AppColors.deleteRed),
          child: const Text('Smazat'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Reusable pinned bottom footer supporting an optional [topSummary] banner,
/// an optional outlined [secondaryLabel] button (e.g., "Uložit a zapsat do
/// deníku" or destructive "Smazat potravinu"), validation [errorMessage], and
/// a primary dark-green action button.
class AppActionFooter extends StatelessWidget {
  final Widget? topSummary;
  final Key? primaryButtonKey;
  final String primaryLabel;
  final VoidCallback? onPrimaryPressed;
  final Key? secondaryButtonKey;
  final String? secondaryLabel;
  final VoidCallback? onSecondaryPressed;
  final bool secondaryDestructive;
  final bool loading;
  final String? errorMessage;

  const AppActionFooter({
    super.key,
    this.topSummary,
    this.primaryButtonKey,
    required this.primaryLabel,
    required this.onPrimaryPressed,
    this.secondaryButtonKey,
    this.secondaryLabel,
    this.onSecondaryPressed,
    this.secondaryDestructive = false,
    this.loading = false,
    this.errorMessage,
  });

  @override
  Widget build(BuildContext context) {
    final secondaryColor =
        secondaryDestructive ? AppColors.deleteRed : AppColors.green;
    final secondaryBorderColor = secondaryDestructive
        ? AppColors.deleteRed.withValues(alpha: 0.65)
        : AppColors.green;

    return Container(
      color: AppColors.background,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (topSummary != null)
            topSummary!
          else
            const Divider(
              height: 1,
              thickness: 1,
              color: AppColors.border,
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.pageHorizontal,
              10,
              AppSpacing.pageHorizontal,
              10,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (errorMessage != null) ...[
                    Text(
                      errorMessage!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 13,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (secondaryLabel != null) ...[
                    SizedBox(
                      height: 46,
                      child: OutlinedButton(
                        key: secondaryButtonKey,
                        onPressed: loading ? null : onSecondaryPressed,
                        style: OutlinedButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          backgroundColor: AppColors.white,
                          foregroundColor: secondaryColor,
                          side: BorderSide(
                            color: secondaryBorderColor,
                            width: 1.25,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadii.button),
                          ),
                          textStyle: AppTextStyles.actionButtonLabel,
                        ),
                        child: Text(secondaryLabel!),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      key: primaryButtonKey,
                      onPressed: loading ? null : onPrimaryPressed,
                      style: ElevatedButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor: AppColors.green,
                        foregroundColor: AppColors.white,
                        disabledBackgroundColor:
                            AppColors.green.withValues(alpha: 0.6),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadii.button),
                        ),
                      ),
                      child: loading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: AppColors.white,
                              ),
                            )
                          : Text(
                              primaryLabel,
                              style: AppTextStyles.primaryButtonLabel,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
