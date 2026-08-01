import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/obd/obd_channel.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../application/obd_channels_controller.dart';
import 'widgets/obd_channel_sheet.dart';

/// Which engine channels a session polls.
///
/// Reached by tapping the adapter's card, because the channels belong to the
/// adapter rather than to the app as a whole.
class ObdChannelsScreen extends ConsumerWidget {
  const ObdChannelsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const ObdChannelsScreen());

  Future<void> _addCustom(BuildContext context, WidgetRef ref) async {
    final ObdChannel? channel = await showObdChannelSheet(context: context);
    if (channel == null) return;
    await ref
        .read(obdChannelsControllerProvider.notifier)
        .upsertCustom(channel);
  }

  Future<void> _editCustom(
    BuildContext context,
    WidgetRef ref,
    ObdChannel existing,
  ) async {
    final ObdChannel? edited = await showObdChannelSheet(
      context: context,
      existing: existing,
    );
    if (edited == null) return;
    await ref
        .read(obdChannelsControllerProvider.notifier)
        .upsertCustom(edited, replacing: existing.name);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ObdChannelsState state = ref.watch(obdChannelsControllerProvider);
    final ObdChannelsController controller = ref.read(
      obdChannelsControllerProvider.notifier,
    );

    return RlScaffold(
      appBar: RlAppBar(
        title: strings.obdChannelsTitle,
        showBackButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: const Icon(Icons.add_rounded, size: 20),
            semanticLabel: strings.obdChannelsAdd,
            onPressed: () => _addCustom(context, ref),
          ),
        ],
      ),
      body: RlPageWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
            vertical: AppSpacing.md,
          ),
          children: <Widget>[
            Text(
              strings.obdChannelsIntro,
              style: context.typography.bodySmall?.copyWith(
                color: context.palette.inkMuted,
              ),
            ),
            if (state.reading != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              RlNotice(
                message: strings.obdChannelTestReading(
                  state.reading!.value.toStringAsFixed(2),
                  _unitSuffix(state, state.reading!.name),
                ),
                tone: RlNoticeTone.success,
              ),
            ],
            if (state.failure != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              RlNotice(message: state.failure!.describe(strings)),
            ],
            if (state.selected.isEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              RlNotice(message: strings.obdChannelsEmptyBody),
            ],
            if (state.retired.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              // The rows carry a two-word marker; the sentence explaining it
              // goes here, where there is room for it.
              RlNotice(
                message: strings.obdChannelsRetiredHint,
                tone: RlNoticeTone.info,
              ),
            ],
            RlSectionHeader(label: strings.obdChannelsStandard),
            for (final ObdChannel channel in state.catalogue)
              _ChannelRow(
                channel: channel,
                isSelected: state.isSelected(channel),
                isRetired: state.isRetired(channel),
                isTesting: state.testing == channel.name,
                onToggle: () => controller.toggle(channel),
                onTest: () => controller.test(channel),
              ),
            if (state.custom.isNotEmpty) ...<Widget>[
              RlSectionHeader(label: strings.obdChannelsCustom),
              for (final ObdChannel channel in state.custom)
                _ChannelRow(
                  channel: channel,
                  isSelected: true,
                  isRetired: state.isRetired(channel),
                  isTesting: state.testing == channel.name,
                  onToggle: () => controller.removeCustom(channel),
                  onTest: () => controller.test(channel),
                  onEdit: () => _editCustom(context, ref, channel),
                ),
            ],
            const SizedBox(height: AppSpacing.xl),
            RlButton(
              label: strings.obdChannelsAdd,
              variant: RlButtonVariant.secondary,
              onPressed: () => _addCustom(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  static String _unitSuffix(ObdChannelsState state, String name) {
    for (final ObdChannel channel in <ObdChannel>[
      ...state.selected,
      ...state.catalogue,
    ]) {
      if (channel.name == name && channel.unit.isNotEmpty) {
        return ' ${channel.unit}';
      }
    }
    return '';
  }
}

class _ChannelRow extends StatelessWidget {
  const _ChannelRow({
    required this.channel,
    required this.isSelected,
    required this.isRetired,
    required this.isTesting,
    required this.onToggle,
    required this.onTest,
    this.onEdit,
  });

  final ObdChannel channel;
  final bool isSelected;

  /// The car refused this one, so the column it produces will be empty. Said
  /// here because the alternative is discovering it in the exported file.
  final bool isRetired;

  final bool isTesting;
  final VoidCallback onToggle;
  final VoidCallback onTest;

  /// Non-null only for a hand-entered channel — a standard one has nothing
  /// worth editing, and letting its scale be changed would leave the name
  /// describing something it no longer is.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return RlListRow(
      label: channel.name,
      // Tapping the row opens a custom channel for editing; a standard one has
      // nothing to edit, so tapping it selects instead.
      onTap: onEdit ?? onToggle,
      tone: isSelected && !isRetired ? null : palette.inkFaint,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Flexible so no future string can overflow the row the way a full
          // sentence here once did.
          Flexible(
            child: Text(
              isRetired
                  ? strings.obdChannelsRetired
                  : strings.obdChannelDetail(
                      channel.requestHex,
                      channel.unit.isEmpty ? '—' : channel.unit,
                    ),
              style: context.typography.labelSmall?.copyWith(
                color: isRetired ? palette.danger : palette.inkFaint,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          RlButton(
            label: strings.obdChannelTest,
            variant: RlButtonVariant.ghost,
            size: RlButtonSize.compact,
            expand: false,
            isBusy: isTesting,
            onPressed: onTest,
          ),
          const SizedBox(width: AppSpacing.xs),
          RlIconButton.plain(
            icon: Icon(
              isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 22,
              color: isSelected ? palette.linkUp : palette.inkFaint,
            ),
            semanticLabel: channel.name,
            onPressed: onToggle,
          ),
        ],
      ),
    );
  }
}
