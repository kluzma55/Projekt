import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../app_tokens.dart';

/// Three-segment page scaffold with optional pinned [header], flexible [body],
/// and optional pinned [footer] (such as a save button or bottom navigation).
///
/// When [scrollable] is `true` (the default), [body] is wrapped in a
/// [SingleChildScrollView] with [bodyPadding] matching the Detail jídla layout.
/// Screens that manage their own scrolling (e.g., [ListView]) can set
/// [scrollable] to `false`.
class AppFormScaffold extends StatelessWidget {
  final Widget? header;
  final Widget body;
  final Widget? footer;
  final Widget? bottomNavigationBar;
  final Color backgroundColor;
  final EdgeInsetsGeometry bodyPadding;
  final bool scrollable;
  final bool useSafeAreaForBody;

  const AppFormScaffold({
    super.key,
    this.header,
    required this.body,
    this.footer,
    this.bottomNavigationBar,
    this.backgroundColor = AppColors.background,
    this.bodyPadding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.pageHorizontal,
      vertical: AppSpacing.pageVertical,
    ),
    this.scrollable = true,
    this.useSafeAreaForBody = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = scrollable
        ? SingleChildScrollView(
            padding: bodyPadding,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: body,
          )
        : Padding(padding: bodyPadding, child: body);

    if (useSafeAreaForBody) {
      content = SafeArea(
        top: header == null,
        bottom: footer == null && bottomNavigationBar == null,
        child: content,
      );
    }

    return Scaffold(
      backgroundColor: backgroundColor,
      bottomNavigationBar: bottomNavigationBar,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          final currentFocus = FocusScope.of(context);
          if (!currentFocus.hasPrimaryFocus &&
              currentFocus.focusedChild != null) {
            FocusManager.instance.primaryFocus?.unfocus();
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?header,
            Expanded(child: content),
            ?footer,
          ],
        ),
      ),
    );
  }
}
