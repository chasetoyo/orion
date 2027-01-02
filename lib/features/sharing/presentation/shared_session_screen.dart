import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../sessions/presentation/session_summary_screen.dart';
import '../application/shared_session.dart';
import '../application/shared_session_lists.dart';
import 'driver_profile_screen.dart';
import 'widgets/driver_avatar.dart';

/// Another driver's session: the same page as one of this driver's own, with
/// nothing on it that changes anything.
///
/// When it can no longer be opened, whatever was open over it is closed and the
/// page says so. A chart that stays up with nothing behind it would leave the
/// driver to work that out.
class SharedSessionScreen extends ConsumerWidget {
  const SharedSessionScreen({required this.sessionId, super.key});

  /// [sessionId] is a `SharedSessionId`.
  static Route<void> route(String sessionId) => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'shared_session'),
    builder: (_) => SharedSessionScreen(sessionId: sessionId),
  );

  final String sessionId;

  static bool _isGone(AsyncValue<SharedSession> session) =>
      session.hasError && session.error is NotFoundFailure;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    ref.listen(sharedSessionProvider(sessionId), (
      AsyncValue<SharedSession>? before,
      AsyncValue<SharedSession> now,
    ) {
      if (!_isGone(now) || (before != null && _isGone(before))) return;
      final ModalRoute<Object?>? page = ModalRoute.of(context);
      Navigator.of(context).popUntil(
        // First, in case this page is itself on its way out.
        (Route<Object?> route) => route == page || route.isFirst,
      );
      ref.invalidate(sharedSessionListProvider);
    });

    final AsyncValue<SharedSession> session = ref.watch(
      sharedSessionProvider(sessionId),
    );
    if (!session.hasError) return SessionSummaryScreen(sessionId: sessionId);
    return RlScaffold(
      appBar: const RlAppBar(title: '', showBackButton: true),
      body: _isGone(session)
          ? RlEmptyState(
              glyph: RlGlyphs.lock,
              title: strings.sharedSessionGoneTitle,
              message: strings.sharedSessionGoneBody,
              actionLabel: strings.actionBack,
              onAction: () => Navigator.of(context).maybePop(),
            )
          : RlFailureState(
              error: session.error,
              onRetry: () =>
                  ref.refresh(sharedSessionProvider(sessionId).future),
            ),
    );
  }
}

/// Whose session it is, over its summary. Opens their profile.
class SharedSessionByline extends ConsumerWidget {
  const SharedSessionByline({required this.sessionId, super.key});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ApiDriver? driver = ref
        .watch(sharedSessionProvider(sessionId))
        .valueOrNull
        ?.driver;
    if (driver == null) return const SizedBox.shrink();
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: RlPressable(
        onPressed: () =>
            Navigator.of(context).push(DriverProfileScreen.route(driver)),
        scale: 0.98,
        darkenOnPress: false,
        semanticLabel: context.strings.sharedSessionSeeProfile(
          driver.displayName,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DriverAvatar(driver: driver, diameter: 28),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  driver.displayName,
                  style: context.typography.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              RlGlyph(
                RlGlyphs.chevronRight,
                size: 14,
                color: context.palette.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What can be done with a session someone else drove: take it off the list.
Future<void> showSharedSessionMenu(BuildContext context, String sessionId) =>
    showRlSheet<void>(
      context: context,
      builder: (_) => _SharedSessionMenu(page: context, sessionId: sessionId),
    );

class _SharedSessionMenu extends ConsumerStatefulWidget {
  const _SharedSessionMenu({required this.page, required this.sessionId});

  /// The page under the sheet, which closes too once the session is off the
  /// list.
  final BuildContext page;
  final String sessionId;

  @override
  ConsumerState<_SharedSessionMenu> createState() => _SharedSessionMenuState();
}

class _SharedSessionMenuState extends ConsumerState<_SharedSessionMenu> {
  bool _leaving = false;
  AppFailure? _failure;

  Future<void> _leave() async {
    if (_leaving) return;
    setState(() {
      _leaving = true;
      _failure = null;
    });
    final NavigatorState navigator = Navigator.of(context);
    final ModalRoute<Object?>? page = ModalRoute.of(widget.page);
    final AppFailure? failure = await ref
        .read(sharedSessionProvider(widget.sessionId).notifier)
        .leave();
    if (!mounted) return;
    if (failure != null) {
      setState(() {
        _leaving = false;
        _failure = failure;
      });
      return;
    }
    ref.invalidate(sharedSessionListProvider);
    navigator.popUntil(
      (Route<Object?> route) => route == page || route.isFirst,
    );
    await navigator.maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return RlSheet(
      title: strings.driverMenu,
      children: <Widget>[
        if (_failure case final AppFailure failure) ...<Widget>[
          RlNotice(message: failure.describe(strings)),
          const SizedBox(height: AppSpacing.md),
        ],
        RlListRow(
          label: strings.sharedSessionRemove,
          glyph: RlGlyphs.close,
          showChevron: false,
          onTap: _leaving ? null : _leave,
        ),
      ],
    );
  }
}
