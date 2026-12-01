import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../app_tokens.dart';

/// Opens a styled modal bottom sheet using [AppBottomSheet].
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color backgroundColor = AppColors.background,
  double topRadius = AppRadii.pill,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: backgroundColor,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(topRadius)),
    ),
    builder: builder,
  );
}

/// Reusable modal bottom sheet content wrapper with keyboard-inset padding,
/// optional drag handle, optional [title], and configurable [trailing] header action.
class AppBottomSheet extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final Widget child;
  final bool showHandle;
  final EdgeInsetsGeometry padding;
  final double titleSpacing;

  const AppBottomSheet({
    super.key,
    this.title,
    this.trailing,
    required this.child,
    this.showHandle = false,
    this.padding = const EdgeInsets.all(AppSpacing.pageHorizontal),
    this.titleSpacing = 18.0,
  });

  @override
  Widget build(BuildContext context) {
    final resolved = padding.resolve(Directionality.of(context));

    return SafeArea(
      top: false,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          final currentFocus = FocusScope.of(context);
          if (!currentFocus.hasPrimaryFocus &&
              currentFocus.focusedChild != null) {
            FocusManager.instance.primaryFocus?.unfocus();
          }
        },
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            resolved.left,
            resolved.top,
            resolved.right,
            resolved.bottom + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showHandle) ...[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.itemGap),
              ],
              if (title != null || trailing != null) ...[
                Row(
                  children: [
                    if (title != null)
                      Expanded(
                        child: Text(
                          title!,
                          style: AppTextStyles.sectionTitle,
                        ),
                      ),
                    ?trailing,
                  ],
                ),
                SizedBox(height: titleSpacing),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}
