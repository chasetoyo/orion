import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// A compact search input.
///
/// Distinct from [RlTextField], which is form-shaped — uppercase label above,
/// error slot below, 54pt tall. A search box has no label, no error and lives
/// in a header, so it gets its own widget rather than a pile of flags on the
/// form one.
class RlSearchField extends StatefulWidget {
  const RlSearchField({
    required this.hint,
    required this.value,
    required this.onChanged,
    required this.clearSemanticLabel,
    super.key,
  });

  final String hint;

  /// Controlled from outside so "Clear filters" can reset it.
  final String value;

  final ValueChanged<String> onChanged;
  final String clearSemanticLabel;

  @override
  State<RlSearchField> createState() => _RlSearchFieldState();
}

class _RlSearchFieldState extends State<RlSearchField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );
  late final FocusNode _focusNode = FocusNode()..addListener(_onFocusChanged);
  bool _focused = false;

  void _onFocusChanged() => setState(() => _focused = _focusNode.hasFocus);

  @override
  void didUpdateWidget(RlSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only push external changes in; echoing the user's own keystrokes back
    // would fight the cursor.
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode
      ..removeListener(_onFocusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return AnimatedContainer(
      duration: AppDurations.instant,
      height: 46,
      // A pill needs more side padding than a box did: at 12 the search icon
      // sat in the curve rather than clear of it.
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surfaceRaised,
        // Fully rounded, like the filter chip beside it: with no band behind
        // them the two have to read as a pair of floating controls, and a
        // softly-cornered box next to a pill reads as two unrelated things.
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
        border: Border.all(
          color: _focused ? palette.accent : palette.hairline,
          width: _focused ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.search_rounded, size: 18, color: palette.inkFaint),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              onChanged: widget.onChanged,
              textInputAction: TextInputAction.search,
              cursorWidth: 1.5,
              cursorRadius: Radius.zero,
              style: context.typography.bodyMedium?.copyWith(
                color: palette.ink,
              ),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                focusedBorder: InputBorder.none,
                enabledBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                hintText: widget.hint,
                hintStyle: context.typography.bodyMedium?.copyWith(
                  color: palette.inkFaint,
                ),
              ),
            ),
          ),
          if (widget.value.isNotEmpty)
            Semantics(
              button: true,
              label: widget.clearSemanticLabel,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  _controller.clear();
                  widget.onChanged('');
                },
                child: Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.sm),
                  child: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: palette.inkMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
