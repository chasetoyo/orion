import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_search_field.dart';
import '../../profile/application/profile_providers.dart';
import '../../profile/presentation/profile_editor_screen.dart';
import '../application/driver_search.dart';
import 'driver_profile_screen.dart';
import 'widgets/driver_buttons.dart';
import 'widgets/driver_row.dart';

/// Looks a driver up by username, to follow them.
///
/// Also how a session is shared with someone: the same search, with another
/// button on each row.
class FindDriversScreen extends ConsumerStatefulWidget {
  const FindDriversScreen({
    this.title,
    this.trailing,
    this.suggestions,
    this.failure,
    super.key,
  });

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'find_drivers'),
    builder: (_) => const FindDriversScreen(),
  );

  /// Takes the place of "Find drivers".
  final String? title;

  /// Takes the place of the follow button on each row.
  final Widget Function(ApiDriver driver)? trailing;

  /// What to show before anything is typed.
  final Widget? suggestions;

  /// Why what a row's own button did failed.
  final AppFailure? failure;

  @override
  ConsumerState<FindDriversScreen> createState() => _FindDriversScreenState();
}

class _FindDriversScreenState extends ConsumerState<FindDriversScreen> {
  String _typed = '';

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiProfile?> profile = ref.watch(profileProvider);

    return RlScaffold(
      appBar: RlAppBar(
        title: widget.title ?? strings.driversFindTitle,
        showBackButton: true,
      ),
      // Only a profile known to be missing: one that didn't load is not.
      body: profile.hasValue && profile.value == null
          ? RlEmptyState(
              glyph: RlGlyphs.person,
              title: strings.sharingNeedsProfileTitle,
              message: strings.sharingNeedsProfileBody,
              actionLabel: strings.profileEmptyAction,
              onAction: () =>
                  Navigator.of(context).push(ProfileEditorScreen.route()),
            )
          : RlPageWidth(
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page,
                      AppSpacing.lg,
                      AppSpacing.page,
                      AppSpacing.sm,
                    ),
                    child: RlSearchField(
                      hint: strings.driversSearchHint,
                      value: _typed,
                      clearSemanticLabel: strings.driversSearchClear,
                      onChanged: (String value) =>
                          setState(() => _typed = value),
                    ),
                  ),
                  if (widget.failure case final AppFailure failure)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.page,
                        vertical: AppSpacing.sm,
                      ),
                      child: RlNotice(message: failure.describe(strings)),
                    ),
                  Expanded(
                    child: _Results(
                      username: searchedUsername(_typed),
                      trailing:
                          widget.trailing ??
                          (ApiDriver driver) => FollowButton(driver: driver),
                      suggestions: widget.suggestions,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({
    required this.username,
    required this.trailing,
    required this.suggestions,
  });

  final String username;
  final Widget Function(ApiDriver driver) trailing;
  final Widget? suggestions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<List<ApiDriver>?> found = ref.watch(
      driverSearchProvider(username),
    );
    return switch (found) {
      AsyncError<List<ApiDriver>?>(:final Object error) => RlFailureState(
        error: error,
        onRetry: () => ref.refresh(driverSearchProvider(username).future),
      ),
      AsyncLoading<List<ApiDriver>?>() => const SizedBox.shrink(),
      AsyncValue<List<ApiDriver>?>(:final List<ApiDriver> value?) =>
        value.isEmpty
            ? RlEmptyState(
                glyph: RlGlyphs.search,
                title: strings.driversSearchNoneTitle,
                message: strings.driversSearchNoneBody,
              )
            : ListView(
                padding: EdgeInsets.only(
                  bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
                ),
                children: <Widget>[
                  for (final ApiDriver driver in value)
                    DriverRow(
                      key: ValueKey<String>(driver.id),
                      driver: driver,
                      trailing: trailing(driver),
                      onTap: () => Navigator.of(
                        context,
                      ).push(DriverProfileScreen.route(driver)),
                    ),
                ],
              ),
      _ =>
        suggestions ??
            RlEmptyState(
              glyph: RlGlyphs.search,
              title: strings.driversSearchIntroTitle,
              message: strings.driversSearchIntroBody,
            ),
    };
  }
}
