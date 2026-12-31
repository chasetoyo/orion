import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../services/session_replay/replay_masks.dart';

/// A text input with the label set above the field rather than floating inside
/// it, a filled body and a hairline that turns accent on focus and danger on
/// error.
///
/// Built on the bare [EditableText] contract via [TextField] with the Material
/// decoration switched off, so the visual language stays ours.
class RlTextField extends StatefulWidget {
  const RlTextField({
    required this.label,
    required this.controller,
    this.hint,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.obscurable = false,
    this.enabled = true,
    this.autofocus = false,
    this.lines = 1,
    this.maxLength,
    this.onSubmitted,
    this.onChanged,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;

  /// Non-null renders the field in its error state with the message beneath.
  final String? errorText;

  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;

  /// Masks input and shows a reveal toggle.
  final bool obscurable;

  final bool enabled;
  final bool autofocus;

  /// How many lines tall it is. More than one takes line breaks, and scrolls
  /// past its height.
  final int lines;

  /// Typing stops here, in characters.
  final int? maxLength;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  State<RlTextField> createState() => _RlTextFieldState();
}

class _RlTextFieldState extends State<RlTextField> {
  late final FocusNode _focusNode = FocusNode()..addListener(_onFocusChanged);
  bool _focused = false;
  bool _obscured = true;

  void _onFocusChanged() => setState(() => _focused = _focusNode.hasFocus);

  @override
  void dispose() {
    _focusNode
      ..removeListener(_onFocusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool hasError = widget.errorText != null;
    final Color borderColor = hasError
        ? palette.destructive
        : _focused
        ? palette.accent
        : palette.hairline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: ShownInReplay(
            child: Text(widget.label, style: context.typography.labelMedium),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AnimatedContainer(
          duration: AppDurations.instant,
          constraints: const BoxConstraints(minHeight: 54),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: const BorderRadius.all(
              Radius.circular(AppRadii.lg + 2),
            ),
            border: Border.all(color: borderColor, width: _focused ? 1.5 : 1),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focusNode,
                  enabled: widget.enabled,
                  autofocus: widget.autofocus,
                  minLines: widget.lines,
                  maxLines: widget.lines,
                  obscureText: widget.obscurable && _obscured,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  autofillHints: widget.autofillHints,
                  autocorrect: !widget.obscurable,
                  enableSuggestions: !widget.obscurable,
                  onSubmitted: widget.onSubmitted,
                  onChanged: widget.onChanged,
                  cursorWidth: 1.5,
                  cursorRadius: Radius.zero,
                  style: context.typography.bodyLarge,
                  inputFormatters: <TextInputFormatter>[
                    if (widget.keyboardType == TextInputType.emailAddress)
                      FilteringTextInputFormatter.deny(RegExp(r'\s')),
                    if (widget.maxLength case final int max)
                      LengthLimitingTextInputFormatter(max),
                  ],
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 17),
                    hintText: widget.hint,
                    hintStyle: context.typography.bodyLarge?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
                ),
              ),
              if (widget.obscurable)
                _RevealToggle(
                  obscured: _obscured,
                  onToggle: () => setState(() => _obscured = !_obscured),
                ),
            ],
          ),
        ),
        AnimatedSize(
          duration: AppDurations.instant,
          alignment: Alignment.topLeft,
          child: hasError
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xs,
                    AppSpacing.sm,
                    AppSpacing.xs,
                    0,
                  ),
                  child: ShownInReplay(
                    child: Text(
                      widget.errorText!,
                      style: context.typography.bodySmall?.copyWith(
                        color: palette.destructive,
                      ),
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _RevealToggle extends StatelessWidget {
  const _RevealToggle({required this.obscured, required this.onToggle});

  final bool obscured;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.only(left: AppSpacing.sm),
        child: Icon(
          obscured ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          size: 20,
          color: context.palette.inkFaint,
        ),
      ),
    );
  }
}
