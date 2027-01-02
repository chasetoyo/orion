import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_choice_row.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../profile/application/profile_providers.dart';
import '../../sessions/application/sessions_providers.dart';
import '../../sessions/presentation/widgets/session_title.dart';
import '../application/driver_lists.dart';
import '../application/paged_list.dart';
import '../application/session_access.dart';
import 'driver_profile_screen.dart';
import 'find_drivers_screen.dart';
import 'widgets/driver_row.dart';

/// Who can open one of this driver's own sessions.
class SessionAccessScreen extends ConsumerWidget {
  const SessionAccessScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'session_access'),
    builder: (_) => SessionAccessScreen(sessionId: sessionId),
  );

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final StoredSession? session = ref
        .watch(sessionByIdProvider(sessionId))
        .valueOrNull;
    final SessionAccessState access = ref.watch(
      sessionAccessProvider(sessionId),
    );
    final bool isPublic =
        ref.watch(profileProvider).valueOrNull?.visibility ==
        ProfileVisibility.public;
    // Shown as picked while the server is being told, and taken back if it
    // says no.
    final SessionVisibility? chosen =
        access.choosing ?? session?.sharedVisibility;
    void choose(SessionVisibility visibility) {
      if (chosen == visibility) return;
      ref
          .read(sessionAccessProvider(sessionId).notifier)
          .setVisibility(visibility);
    }

    return RlScaffold(
      appBar: RlAppBar(
        title: strings.accessTitle,
        eyebrow: session == null ? null : sessionTitle(session, strings),
        showBackButton: true,
      ),
      body: RlPageWidth(
        child: ListView(
          padding: EdgeInsets.only(
            top: AppSpacing.lg,
            bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          ),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (access.failure case final failure?) ...<Widget>[
                    RlNotice(message: failure.describe(strings)),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  RlGroup(
                    children: <Widget>[
                      RlChoiceRow(
                        label: isPublic
                            ? strings.accessEveryone
                            : strings.accessFollowers,
                        subtitle: isPublic
                            ? strings.accessEveryoneDetail
                            : strings.accessFollowersDetail,
                        selected: chosen == SessionVisibility.profile,
                        onTap: () => choose(SessionVisibility.profile),
                      ),
                      RlChoiceRow(
                        label: strings.accessPrivate,
                        subtitle: strings.accessPrivateDetail,
                        selected: chosen == SessionVisibility.private,
                        onTap: () => choose(SessionVisibility.private),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    child: Text(
                      session?.isFreeDrive ?? false
                          ? '${strings.accessReadOnlyNote} '
                                '${strings.accessDriveNote}'
                          : strings.accessReadOnlyNote,
                      style: context.typography.bodySmall?.copyWith(
                        color: context.palette.inkMuted,
                      ),
                    ),
                  ),
                  RlSectionHeader(label: strings.accessSharedSection),
                ],
              ),
            ),
            _SharedWith(sessionId: sessionId),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.sm,
                AppSpacing.page,
                0,
              ),
              child: RlButton(
                label: strings.accessAddDriver,
                variant: RlButtonVariant.secondary,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: 'share_with_driver'),
                    builder: (_) => _ShareWithScreen(sessionId: sessionId),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Finds someone to share the session with.
class _ShareWithScreen extends ConsumerWidget {
  const _ShareWithScreen({required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FindDriversScreen(
    title: context.strings.accessAddDriverTitle,
    trailing: (ApiDriver driver) =>
        _ShareButton(sessionId: sessionId, driver: driver),
    suggestions: _Following(sessionId: sessionId),
    failure: ref.watch(
      sessionAccessProvider(sessionId).select((SessionAccessState s) {
        return s.failure;
      }),
    ),
  );
}

class _SharedWith extends ConsumerWidget {
  const _SharedWith({required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<ApiDriver>> shares = ref.watch(
      sessionSharesProvider(sessionId),
    );
    if (shares.hasError) {
      return RlFailureState(
        error: shares.error,
        onRetry: () => ref.refresh(sessionSharesProvider(sessionId).future),
      );
    }
    return Column(
      children: <Widget>[
        for (final ApiDriver driver
            in shares.valueOrNull ?? const <ApiDriver>[])
          DriverRow(
            key: ValueKey<String>(driver.id),
            driver: driver,
            trailing: _ShareButton(
              sessionId: sessionId,
              driver: driver,
              removes: true,
            ),
            onTap: () =>
                Navigator.of(context).push(DriverProfileScreen.route(driver)),
          ),
      ],
    );
  }
}

/// Shares the session with a driver, or stops. [removes] says "Remove" where
/// everyone listed already has it.
class _ShareButton extends ConsumerWidget {
  const _ShareButton({
    required this.sessionId,
    required this.driver,
    this.removes = false,
  });

  final String sessionId;
  final ApiDriver driver;
  final bool removes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final SessionAccessState access = ref.watch(
      sessionAccessProvider(sessionId),
    );
    final bool shared = ref.watch(
      sessionSharesProvider(sessionId).select(
        (AsyncValue<List<ApiDriver>> all) =>
            all.valueOrNull?.any((ApiDriver d) => d.id == driver.id) ?? false,
      ),
    );
    final SessionAccessController controller = ref.read(
      sessionAccessProvider(sessionId).notifier,
    );
    return RlButton(
      label: removes
          ? strings.driverRemove
          : shared
          ? strings.accessShared
          : strings.accessShare,
      variant: shared ? RlButtonVariant.secondary : RlButtonVariant.primary,
      size: RlButtonSize.compact,
      expand: false,
      isBusy: access.busyDriver == driver.id,
      onPressed: access.isBusy
          ? null
          : () => shared
                ? controller.unshare(driver.id)
                : controller.share(driver.id),
    );
  }
}

/// The likeliest drivers to share with, before anything is typed.
class _Following extends ConsumerWidget {
  const _Following({required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PagedList<ApiDriver>? following = ref
        .watch(driverListProvider(DriverListKind.following))
        .valueOrNull;
    final List<ApiDriver> drivers = <ApiDriver>[
      for (final ApiDriver driver in following?.items ?? const <ApiDriver>[])
        if (driver.following == FollowState.following) driver,
    ];
    return ListView(
      padding: EdgeInsets.only(
        bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
      ),
      children: <Widget>[
        if (drivers.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            child: RlSectionHeader(label: context.strings.followingTitle),
          )
        else
          Padding(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: Text(
              context.strings.driversSearchIntroBody,
              style: context.typography.bodyMedium?.copyWith(
                color: context.palette.inkMuted,
              ),
            ),
          ),
        for (final ApiDriver driver in drivers)
          DriverRow(
            key: ValueKey<String>(driver.id),
            driver: driver,
            trailing: _ShareButton(sessionId: sessionId, driver: driver),
          ),
      ],
    );
  }
}
