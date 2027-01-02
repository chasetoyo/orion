import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../settings/presentation/report_problem_screen.dart';
import '../application/drivers.dart';
import '../application/paged_list.dart';
import '../application/shared_session.dart';
import '../application/shared_session_lists.dart';
import 'driver_list_screen.dart';
import 'widgets/driver_avatar.dart';
import 'widgets/driver_buttons.dart';
import 'widgets/paged_slivers.dart';
import 'widgets/shared_session_row.dart';
import 'widgets/social_figures.dart';

/// Another driver's page: who they are, where the two stand, and the sessions
/// this driver can open.
class DriverProfileScreen extends ConsumerStatefulWidget {
  const DriverProfileScreen({required this.driver, super.key});

  static Route<void> route(ApiDriver driver) => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'driver_profile'),
    builder: (_) => DriverProfileScreen(driver: driver),
  );

  /// As the list had them, so the page doesn't open empty.
  final ApiDriver driver;

  @override
  ConsumerState<DriverProfileScreen> createState() =>
      _DriverProfileScreenState();
}

class _DriverProfileScreenState extends ConsumerState<DriverProfileScreen> {
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    // They may have gone private, or gone, while the app was away.
    onResume: () => unawaited(_refresh()),
  );

  String get _id => widget.driver.id;

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final ProviderBase<Object?> sessions = sharedSessionListProvider(_id);
    try {
      ref.invalidate(driverProfileProvider(_id));
      await ref.read(driverProfileProvider(_id).future);
    } on AppFailure {
      // The page shows it.
    }
    if (mounted && ref.exists(sessions)) {
      await ref.read(sharedSessionListProvider(_id).notifier).refresh();
    }
  }

  Future<void> _menu(ApiDriver driver) async {
    final _DriverMenuChoice? choice = await showRlSheet<_DriverMenuChoice>(
      context: context,
      builder: (_) => _DriverMenu(driver: driver),
    );
    if (choice == null || !mounted) return;
    final AppStrings strings = context.strings;
    switch (choice) {
      case _DriverMenuChoice.removeFollower:
        await confirmRemoveFollower(context, ref, driver);
      case _DriverMenuChoice.report:
        await Navigator.of(context).push(
          ReportProblemScreen.route(
            note: strings.driverReportNote(driver.username),
          ),
        );
      case _DriverMenuChoice.block:
        final bool? sure = await RlSheet.confirm(
          context: context,
          title: strings.driverBlockTitle(driver.displayName),
          message: strings.driverBlockBody,
          confirmLabel: strings.driverBlock,
          cancelLabel: strings.actionCancel,
          isDestructive: true,
        );
        if (sure != true || !mounted) return;
        final bool blocked = await ref
            .read(driverActionsProvider(_id).notifier)
            .block();
        if (blocked && mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiDriverProfile> profile = ref.watch(
      driverProfileProvider(_id),
    );
    final ApiDriver driver =
        ref.watch(
          driversProvider.select((Map<String, ApiDriver> all) => all[_id]),
        ) ??
        widget.driver;
    final Object? error = profile.hasError ? profile.error : null;
    final bool gone = error is NotFoundFailure;
    final bool open = driver.canView && error == null;
    final AsyncValue<PagedList<SharedSession>>? sessions = open
        ? ref.watch(sharedSessionListProvider(_id))
        : null;
    final PagedList<SharedSession>? list =
        sessions != null && !sessions.hasError ? sessions.valueOrNull : null;
    final bool empty = list != null && list.items.isEmpty;

    return RlScaffold(
      appBar: RlAppBar(
        title: '',
        showBackButton: true,
        actions: <Widget>[
          if (!gone)
            RlIconButton(
              icon: const RlGlyph(RlGlyphs.more),
              semanticLabel: strings.driverMenu,
              onPressed: () => _menu(driver),
            ),
        ],
      ),
      body: RlPageWidth(
        child: PagedScroll<SharedSession>(
          list: empty ? null : list,
          onRefresh: _refresh,
          onLoadMore: () =>
              ref.read(sharedSessionListProvider(_id).notifier).loadMore(),
          slivers: <Widget>[
            if (gone)
              RlSliverScreenCenter(
                child: RlEmptyState(
                  glyph: RlGlyphs.person,
                  title: strings.driverGoneTitle,
                  message: strings.driverGoneBody,
                ),
              )
            else ...<Widget>[
              SliverToBoxAdapter(
                child: _Head(driver: driver, stats: profile.valueOrNull?.stats),
              ),
              if (error != null)
                SliverToBoxAdapter(
                  child: RlFailureState(error: error, onRetry: _refresh),
                )
              else if (!driver.canView)
                SliverToBoxAdapter(child: _Locked(driver: driver))
              else if (sessions != null && sessions.hasError)
                SliverToBoxAdapter(
                  child: RlFailureState(
                    error: sessions.error,
                    onRetry: _refresh,
                  ),
                )
              else if (empty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxl),
                    child: RlEmptyState(
                      glyph: RlGlyphs.stopwatch,
                      title: strings.driverNoSessionsTitle,
                      message: strings.driverNoSessionsBody(driver.displayName),
                    ),
                  ),
                )
              else
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.gutter,
                    ),
                    child: RlSectionHeader(
                      label: strings.driverSessionsSection,
                    ),
                  ),
                ),
            ],
          ],
          itemBuilder: (BuildContext context, SharedSession shared) =>
              SharedSessionRow(
                key: ValueKey<String>(shared.session.id),
                shared: shared,
                showDriver: false,
              ),
        ),
      ),
    );
  }
}

/// Photo, name and username, what they have shared, and where the two stand.
class _Head extends ConsumerWidget {
  const _Head({required this.driver, required this.stats});

  final ApiDriver driver;

  /// Null until it arrives, and for good on a profile that can't be seen.
  final ApiSharedStats? stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppFailure? failure = ref.watch(
      driverActionsProvider(
        driver.id,
      ).select((DriverActionState s) => s.failure),
    );
    final ApiSharedStats? stats = this.stats;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.lg,
        AppSpacing.page,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              DriverAvatar(driver: driver, diameter: 68),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: Text(
                        driver.displayName,
                        style: context.typography.titleLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      strings.driverUsername(driver.username),
                      style: context.typography.bodySmall?.copyWith(
                        color: context.palette.accent,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (stats != null && driver.canView) ...<Widget>[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        strings.profileSessionCount(stats.sessions),
                        style: context.typography.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (stats != null && driver.canView) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            SocialFigures(
              followers: stats.followers,
              following: stats.following,
            ),
          ],
          if (driver.followsYou == FollowState.requested) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            _AskedToFollow(driver: driver),
          ],
          const SizedBox(height: AppSpacing.lg),
          FollowButton(driver: driver, expand: true),
          if (failure != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            RlNotice(message: failure.describe(strings)),
          ],
        ],
      ),
    );
  }
}

class _AskedToFollow extends StatelessWidget {
  const _AskedToFollow({required this.driver});

  final ApiDriver driver;

  @override
  Widget build(BuildContext context) => RlCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          context.strings.driverAskedToFollow(driver.displayName),
          style: context.typography.bodyLarge,
        ),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: RequestButtons(driverId: driver.id),
        ),
      ],
    ),
  );
}

class _Locked extends StatelessWidget {
  const _Locked({required this.driver});

  final ApiDriver driver;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxl),
      child: RlEmptyState(
        glyph: RlGlyphs.lock,
        title: strings.driverLockedTitle,
        message: driver.following == FollowState.requested
            ? strings.driverLockedRequestedBody(driver.displayName)
            : strings.driverLockedBody(driver.displayName),
      ),
    );
  }
}

enum _DriverMenuChoice { removeFollower, report, block }

class _DriverMenu extends StatelessWidget {
  const _DriverMenu({required this.driver});

  final ApiDriver driver;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    void choose(_DriverMenuChoice choice) => Navigator.of(context).pop(choice);
    return RlSheet(
      title: driver.displayName,
      children: <Widget>[
        RlSheetMenu(
          children: <Widget>[
            if (driver.followsYou == FollowState.following)
              RlListRow(
                label: strings.driverRemoveFollower,
                glyph: RlGlyphs.close,
                showChevron: false,
                onTap: () => choose(_DriverMenuChoice.removeFollower),
              ),
            RlListRow(
              label: strings.driverReport,
              icon: Icons.flag_outlined,
              showChevron: false,
              onTap: () => choose(_DriverMenuChoice.report),
            ),
            RlListRow(
              label: strings.driverBlock,
              icon: Icons.block_rounded,
              tone: context.palette.destructive,
              showChevron: false,
              onTap: () => choose(_DriverMenuChoice.block),
            ),
          ],
        ),
      ],
    );
  }
}
