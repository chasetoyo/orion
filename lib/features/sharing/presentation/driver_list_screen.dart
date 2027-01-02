import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../application/driver_lists.dart';
import '../application/drivers.dart';
import '../application/paged_list.dart';
import 'driver_profile_screen.dart';
import 'find_drivers_screen.dart';
import 'widgets/driver_buttons.dart';
import 'widgets/driver_row.dart';
import 'widgets/paged_slivers.dart';

/// This driver's followers, who they follow, who is waiting for an answer, or
/// who they blocked.
class DriverListScreen extends ConsumerWidget {
  const DriverListScreen({required this.kind, super.key});

  static Route<void> route(DriverListKind kind) => MaterialPageRoute<void>(
    settings: RouteSettings(
      name: switch (kind) {
        DriverListKind.followers => 'followers',
        DriverListKind.following => 'following',
        DriverListKind.requests => 'follow_requests',
        DriverListKind.blocked => 'blocked_drivers',
      },
    ),
    builder: (_) => DriverListScreen(kind: kind),
  );

  final DriverListKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<PagedList<ApiDriver>> drivers = ref.watch(
      driverListProvider(kind),
    );
    final DriverListController controller = ref.read(
      driverListProvider(kind).notifier,
    );
    final PagedList<ApiDriver>? list = drivers.hasError
        ? null
        : drivers.valueOrNull;
    final bool empty = list != null && list.items.isEmpty;

    return RlScaffold(
      appBar: RlAppBar(
        title: switch (kind) {
          DriverListKind.followers => strings.followersTitle,
          DriverListKind.following => strings.followingTitle,
          DriverListKind.requests => strings.requestsTitle,
          DriverListKind.blocked => strings.blockedTitle,
        },
        showBackButton: true,
        actions: <Widget>[
          if (kind == DriverListKind.following)
            RlIconButton(
              icon: const RlGlyph(RlGlyphs.search),
              semanticLabel: strings.driversFindTitle,
              onPressed: () =>
                  Navigator.of(context).push(FindDriversScreen.route()),
            ),
        ],
      ),
      body: RlPageWidth(
        child: PagedScroll<ApiDriver>(
          list: empty ? null : list,
          onRefresh: controller.refresh,
          onLoadMore: controller.loadMore,
          slivers: <Widget>[
            if (drivers.hasError)
              RlSliverScreenCenter(
                child: RlFailureState(
                  error: drivers.error,
                  onRetry: controller.refresh,
                ),
              )
            else if (empty)
              RlSliverScreenCenter(child: _Empty(kind: kind))
            else if (kind == DriverListKind.requests && list != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    AppSpacing.lg,
                    AppSpacing.page,
                    AppSpacing.sm,
                  ),
                  child: Text(
                    strings.requestsIntro,
                    style: context.typography.bodyMedium?.copyWith(
                      color: context.palette.inkMuted,
                    ),
                  ),
                ),
              )
            else
              const SliverPadding(padding: EdgeInsets.only(top: AppSpacing.sm)),
          ],
          itemBuilder: (BuildContext context, ApiDriver driver) => DriverRow(
            key: ValueKey<String>(driver.id),
            driver: driver,
            trailing: switch (kind) {
              DriverListKind.following => FollowButton(driver: driver),
              DriverListKind.requests => RequestButtons(driverId: driver.id),
              DriverListKind.followers || DriverListKind.blocked =>
                _RemoveButton(driver: driver, kind: kind),
            },
            // A blocked driver's page is as closed to this one as theirs is.
            onTap: kind == DriverListKind.blocked
                ? null
                : () => Navigator.of(
                    context,
                  ).push(DriverProfileScreen.route(driver)),
          ),
        ),
      ),
    );
  }
}

/// Takes a follower away, or lifts a block.
class _RemoveButton extends ConsumerWidget {
  const _RemoveButton({required this.driver, required this.kind});

  final ApiDriver driver;
  final DriverListKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final bool unblocks = kind == DriverListKind.blocked;
    return RlButton(
      label: unblocks ? strings.driverUnblock : strings.driverRemove,
      variant: RlButtonVariant.secondary,
      size: RlButtonSize.compact,
      expand: false,
      isBusy: ref.watch(
        driverActionsProvider(
          driver.id,
        ).select((DriverActionState s) => s.isBusy),
      ),
      onPressed: unblocks
          ? ref.read(driverActionsProvider(driver.id).notifier).unblock
          : () => confirmRemoveFollower(context, ref, driver),
    );
  }
}

/// Asks first, because only the other driver can undo it.
Future<void> confirmRemoveFollower(
  BuildContext context,
  WidgetRef ref,
  ApiDriver driver,
) async {
  final AppStrings strings = context.strings;
  final bool? sure = await RlSheet.confirm(
    context: context,
    title: strings.driverRemoveFollowerTitle(driver.displayName),
    message: strings.driverRemoveFollowerBody,
    confirmLabel: strings.driverRemove,
    cancelLabel: strings.actionCancel,
    isDestructive: true,
  );
  if (sure != true || !context.mounted) return;
  await ref.read(driverActionsProvider(driver.id).notifier).removeFollower();
}

class _Empty extends StatelessWidget {
  const _Empty({required this.kind});

  final DriverListKind kind;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final bool following = kind == DriverListKind.following;
    return RlEmptyState(
      glyph: RlGlyphs.person,
      title: switch (kind) {
        DriverListKind.followers => strings.followersEmptyTitle,
        DriverListKind.following => strings.followingEmptyTitle,
        DriverListKind.requests => strings.requestsEmptyTitle,
        DriverListKind.blocked => strings.blockedEmptyTitle,
      },
      message: switch (kind) {
        DriverListKind.followers => strings.followersEmptyBody,
        DriverListKind.following => strings.followingEmptyBody,
        DriverListKind.requests => strings.requestsEmptyBody,
        DriverListKind.blocked => strings.blockedEmptyBody,
      },
      actionLabel: following ? strings.driversFindTitle : null,
      onAction: following
          ? () => Navigator.of(context).push(FindDriversScreen.route())
          : null,
    );
  }
}
