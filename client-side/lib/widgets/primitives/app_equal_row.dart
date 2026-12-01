import 'package:flutter/material.dart';
import '../app_tokens.dart';

/// Lays out [children] in a horizontal [Row] where every item receives an
/// identical [Expanded] width, with [gap] inserted strictly between items.
///
/// Putting spacing between [Expanded] slots rather than wrapping items in
/// per-child [Padding] prevents the first or last item from ending up wider
/// or narrower than its siblings.
class AppEqualRow extends StatelessWidget {
  final List<Widget> children;
  final double gap;
  final CrossAxisAlignment crossAxisAlignment;
  final double? itemHeight;

  const AppEqualRow({
    super.key,
    required this.children,
    this.gap = AppSpacing.itemGap,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.itemHeight,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: crossAxisAlignment,
      children: [
        for (int i = 0; i < children.length; i++) ...[
          if (i > 0 && gap > 0) SizedBox(width: gap),
          Expanded(
            child: itemHeight != null
                ? SizedBox(height: itemHeight, child: children[i])
                : children[i],
          ),
        ],
      ],
    );
  }
}
