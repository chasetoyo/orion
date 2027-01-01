import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/obd/obd_channel.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../../widgets/rl_switch_row.dart';
import '../../../../widgets/rl_text_field.dart';

/// Collects a hand-entered channel, or edits one that already exists.
///
/// Returns the channel, or null if the driver backed out.
Future<ObdChannel?> showObdChannelSheet({
  required BuildContext context,
  ObdChannel? existing,
  VoidCallback? onDelete,
}) {
  return showRlSheet<ObdChannel>(
    context: context,
    builder: (BuildContext sheetContext) =>
        ObdChannelSheet(existing: existing, onDelete: onDelete),
  );
}

class ObdChannelSheet extends StatefulWidget {
  const ObdChannelSheet({this.existing, this.onDelete, super.key});

  final ObdChannel? existing;

  /// Null for a channel that is not there yet.
  final VoidCallback? onDelete;

  @override
  State<ObdChannelSheet> createState() => _ObdChannelSheetState();
}

class _ObdChannelSheetState extends State<ObdChannelSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _unit = TextEditingController(
    text: widget.existing?.unit ?? '',
  );
  late final TextEditingController _mode = TextEditingController(
    text: (widget.existing?.mode ?? 0x22).toRadixString(16).toUpperCase(),
  );
  late final TextEditingController _pid = TextEditingController(
    text: widget.existing?.pidHex ?? '',
  );
  late final TextEditingController _bytes = TextEditingController(
    text: '${widget.existing?.byteCount ?? 1}',
  );
  late final TextEditingController _scale = TextEditingController(
    text: '${widget.existing?.scale ?? 1}',
  );
  late final TextEditingController _offset = TextEditingController(
    text: '${widget.existing?.offset ?? 0}',
  );
  late final TextEditingController _header = TextEditingController(
    text: widget.existing?.header ?? '',
  );

  late bool _signed = widget.existing?.signed ?? false;
  String? _nameError;
  String? _pidError;
  String? _numberError;

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _mode.dispose();
    _pid.dispose();
    _bytes.dispose();
    _scale.dispose();
    _offset.dispose();
    _header.dispose();
    super.dispose();
  }

  Future<void> _delete(VoidCallback onDelete) async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.obdChannelDeleteTitle,
      message: strings.obdChannelDeleteBody(widget.existing!.name),
      confirmLabel: strings.obdChannelDelete,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true || !mounted) return;
    onDelete();
    navigator.pop();
  }

  void _submit() {
    final AppStrings strings = context.strings;
    final String name = _name.text.trim();
    final String pid = _pid.text.trim().replaceAll(RegExp(r'[\s:]'), '');

    final bool pidIsBytes =
        pid.isNotEmpty &&
        pid.length.isEven &&
        RegExp(r'^[0-9a-fA-F]+$').hasMatch(pid);
    final int? mode = int.tryParse(_mode.text.trim(), radix: 16);
    final int? bytes = int.tryParse(_bytes.text.trim());
    final double? scale = double.tryParse(_scale.text.trim());
    final double? offset = double.tryParse(_offset.text.trim());

    setState(() {
      _nameError = name.isEmpty ? strings.obdChannelInvalidName : null;
      _pidError = pidIsBytes ? null : strings.obdChannelInvalidPid;
      _numberError =
          mode == null ||
              bytes == null ||
              bytes < 1 ||
              bytes > 4 ||
              scale == null ||
              offset == null
          ? strings.obdChannelInvalidNumber
          : null;
    });

    if (_nameError != null || _pidError != null || _numberError != null) return;

    Navigator.of(context).pop(
      ObdChannel(
        name: name,
        unit: _unit.text.trim(),
        mode: mode!,
        pidHex: pid.toUpperCase(),
        byteCount: bytes!,
        signed: _signed,
        scale: scale!,
        offset: offset!,
        header: _header.text.trim().isEmpty ? null : _header.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return RlSheet(
      title: widget.existing == null
          ? strings.obdChannelsAdd
          : strings.obdChannelsCustom,
      message: strings.obdChannelFormulaHelp,
      children: <Widget>[
        RlTextField(
          label: strings.obdChannelName,
          controller: _name,
          hint: strings.obdChannelNameHint,
          errorText: _nameError,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          strings.obdChannelNameHelp,
          style: context.typography.labelSmall?.copyWith(
            color: context.palette.inkFaint,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: RlTextField(
                label: strings.obdChannelMode,
                controller: _mode,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: 2,
              child: RlTextField(
                label: strings.obdChannelPid,
                controller: _pid,
                hint: strings.obdChannelPidHint,
                errorText: _pidError,
                textInputAction: TextInputAction.next,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: RlTextField(
                label: strings.obdChannelBytes,
                controller: _bytes,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: RlTextField(
                label: strings.obdChannelScale,
                controller: _scale,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: RlTextField(
                label: strings.obdChannelOffset,
                controller: _offset,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                textInputAction: TextInputAction.next,
              ),
            ),
          ],
        ),
        if (_numberError != null) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          Text(
            _numberError!,
            style: context.typography.labelSmall?.copyWith(
              color: context.palette.danger,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: RlTextField(
                label: strings.obdChannelUnit,
                controller: _unit,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: RlTextField(
                label: strings.obdChannelHeader,
                controller: _header,
                hint: strings.obdChannelHeaderHint,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        RlSwitchRow(
          label: context.strings.obdChannelSigned,
          value: _signed,
          onChanged: (bool next) {
            HapticFeedback.selectionClick();
            setState(() => _signed = next);
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        RlButton(label: strings.obdChannelSave, onPressed: _submit),
        if (widget.onDelete case final VoidCallback onDelete) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          RlButton(
            label: strings.obdChannelDelete,
            variant: RlButtonVariant.dangerQuiet,
            onPressed: () => _delete(onDelete),
          ),
        ],
      ],
    );
  }
}
