import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_colors.dart';
import '../app_tokens.dart';

/// Reusable swipe-to-delete wrapper with gesture/threshold protection.
///
/// Requires dragging past [dismissThreshold] (default `0.55` of row width)
/// before committing so casual or slightly diagonal vertical scroll gestures
/// snap safely back instead of deleting. Transitions background color and
/// triggers subtle haptic feedback when the threshold is crossed.
class AppSwipeToDelete extends StatefulWidget {
  final Key dismissKey;
  final Widget child;
  final ConfirmDismissCallback? confirmDismiss;
  final VoidCallback? onDismissed;
  final DismissDirection direction;
  final double dismissThreshold;
  final String label;
  final IconData icon;
  final Color idleBackgroundColor;
  final Color armedBackgroundColor;
  final Color backgroundColor;
  final bool hapticOnThreshold;

  const AppSwipeToDelete({
    super.key,
    required this.dismissKey,
    required this.child,
    this.confirmDismiss,
    this.onDismissed,
    this.direction = DismissDirection.endToStart,
    this.dismissThreshold = 0.55,
    this.label = 'Smazat',
    this.icon = Icons.delete_outline,
    this.idleBackgroundColor = AppColors.deleteSoftRed,
    this.armedBackgroundColor = AppColors.deleteRed,
    this.backgroundColor = AppColors.cardBg,
    this.hapticOnThreshold = true,
  });

  @override
  State<AppSwipeToDelete> createState() => _AppSwipeToDeleteState();
}

class _AppSwipeToDeleteState extends State<AppSwipeToDelete> {
  bool _thresholdReached = false;

  void _handleUpdate(DismissUpdateDetails details) {
    if (widget.hapticOnThreshold &&
        details.reached &&
        !details.previousReached) {
      HapticFeedback.mediumImpact();
    }
    if (_thresholdReached != details.reached) {
      setState(() {
        _thresholdReached = details.reached;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = _thresholdReached
        ? widget.armedBackgroundColor
        : widget.idleBackgroundColor;
    final fgColor = _thresholdReached ? AppColors.white : AppColors.deleteRed;
    final isStartToEnd = widget.direction == DismissDirection.startToEnd;

    return Dismissible(
      key: widget.dismissKey,
      direction: widget.direction,
      dismissThresholds: {widget.direction: widget.dismissThreshold},
      confirmDismiss: widget.confirmDismiss,
      onUpdate: _handleUpdate,
      onDismissed: (_) => widget.onDismissed?.call(),
      background: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        color: bgColor,
        alignment: isStartToEnd ? Alignment.centerLeft : Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _thresholdReached ? Icons.delete : widget.icon,
              color: fgColor,
              size: 22,
            ),
            const SizedBox(width: AppSpacing.smallGap),
            Flexible(
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fgColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
      child: Material(
        color: widget.backgroundColor,
        child: widget.child,
      ),
    );
  }
}
