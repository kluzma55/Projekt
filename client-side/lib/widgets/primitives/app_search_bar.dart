import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../app_tokens.dart';

/// Unified pill-shaped search bar used across food and activity search screens.
///
/// Renders a consistent [minHeight] container with a leading search icon,
/// borderless inner [TextField], optional clear (`×`) button when non-empty,
/// and an optional [trailing] widget separated by a vertical divider.
class AppSearchBar extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool enabled;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final bool showClearButton;
  final Widget? trailing;
  final TextInputType keyboardType;
  final double minHeight;
  final double borderRadius;
  final Color fillColor;
  final Color borderColor;
  final Color focusedBorderColor;

  const AppSearchBar({
    super.key,
    required this.controller,
    this.focusNode,
    this.enabled = true,
    required this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.onClear,
    this.showClearButton = true,
    this.trailing,
    this.keyboardType = TextInputType.text,
    this.minHeight = 52.0,
    this.borderRadius = AppRadii.pill,
    this.fillColor = AppColors.white,
    this.borderColor = AppColors.border,
    this.focusedBorderColor = AppColors.green,
  });

  @override
  State<AppSearchBar> createState() => _AppSearchBarState();
}

class _AppSearchBarState extends State<AppSearchBar> {
  FocusNode? _ownedFocusNode;
  bool _hasFocus = false;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_ownedFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _effectiveFocusNode.addListener(_handleFocusChange);
    widget.controller.addListener(_handleTextChange);
    _hasFocus = _effectiveFocusNode.hasFocus;
  }

  @override
  void didUpdateWidget(covariant AppSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownedFocusNode)
          ?.removeListener(_handleFocusChange);
      _effectiveFocusNode.addListener(_handleFocusChange);
      _hasFocus = _effectiveFocusNode.hasFocus;
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleTextChange);
      widget.controller.addListener(_handleTextChange);
    }
  }

  @override
  void dispose() {
    (widget.focusNode ?? _ownedFocusNode)?.removeListener(_handleFocusChange);
    _ownedFocusNode?.dispose();
    widget.controller.removeListener(_handleTextChange);
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted) {
      setState(() => _hasFocus = _effectiveFocusNode.hasFocus);
    }
  }

  void _handleTextChange() {
    if (mounted) {
      setState(() {});
    }
  }

  void _clear() {
    if (widget.onClear != null) {
      widget.onClear!();
      return;
    }
    widget.controller.clear();
    widget.onChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final hasText = widget.controller.text.isNotEmpty;

    return Container(
      constraints: BoxConstraints(minHeight: widget.minHeight),
      decoration: BoxDecoration(
        color: widget.fillColor,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(
          color: _hasFocus ? widget.focusedBorderColor : widget.borderColor,
          width: _hasFocus ? 1.5 : 1.0,
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: TextFieldTapRegion(
                child: Row(
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.enabled
                          ? () {
                              _effectiveFocusNode.requestFocus();
                              widget.onTap?.call();
                            }
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 14, right: 8),
                        child: Icon(
                          Icons.search,
                          color: widget.focusedBorderColor,
                          size: 22,
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: widget.controller,
                        focusNode: _effectiveFocusNode,
                        enabled: widget.enabled,
                        keyboardType: widget.keyboardType,
                        onTap: widget.onTap,
                        onChanged: widget.onChanged,
                        onSubmitted: widget.onSubmitted,
                        onTapOutside: (_) =>
                            FocusManager.instance.primaryFocus?.unfocus(),
                        textInputAction: TextInputAction.search,
                        cursorColor: widget.focusedBorderColor,
                        style: AppTextStyles.body,
                        decoration: InputDecoration(
                          hintText: widget.hintText,
                          hintStyle: const TextStyle(color: AppColors.hint),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 14,
                          ),
                        ),
                      ),
                    ),
                    if (widget.showClearButton && hasText)
                      IconButton(
                        onPressed: widget.enabled ? _clear : null,
                        tooltip: 'Vymazat',
                        icon: const Icon(
                          Icons.close,
                          size: 19,
                          color: AppColors.muted,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (widget.trailing != null) ...[
              Container(
                width: 1,
                margin: const EdgeInsets.symmetric(vertical: 10),
                color: widget.borderColor,
              ),
              widget.trailing!,
            ] else
              const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }
}

/// Reusable EAN barcode scanner action matching the `Hledat jídlo` search bar.
class AppEanScanButton extends StatelessWidget {
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double iconSize;
  final double maxWidth;

  const AppEanScanButton({
    super.key,
    required this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    this.borderRadius = AppRadii.pill,
    this.iconSize = 20.0,
    this.maxWidth = 108.0,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.horizontal(
        right: Radius.circular(borderRadius),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.qr_code_scanner,
                size: iconSize,
                color: AppColors.darkGreen,
              ),
              const SizedBox(height: 2),
              const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Skenovat EAN',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.05,
                    fontWeight: FontWeight.w500,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
