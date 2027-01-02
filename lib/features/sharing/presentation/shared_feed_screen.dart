import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../application/paged_list.dart';
import '../application/shared_session.dart';
import '../application/shared_session_lists.dart';
import 'find_drivers_screen.dart';
import 'widgets/paged_slivers.dart';
import 'widgets/shared_session_row.dart';

/// Sessions by the drivers this one follows, and those shared by name.
class SharedFeedScreen extends ConsumerWidget {
  const SharedFeedScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'shared_sessions'),
    builder: (_) => const SharedFeedScreen(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<PagedList<SharedSession>> sessions = ref.watch(
      sharedSessionListProvider(null),
    );
    final SharedSessionListController controller = ref.read(
      sharedSessionListProvider(null).notifier,
    );
    final PagedList<SharedSession>? list = sessions.hasError
        ? null
        : sessions.valueOrNull;
    final bool empty = list != null && list.items.isEmpty;
    void find() => Navigator.of(context).push(FindDriversScreen.route());

    return RlScaffold(
      appBar: RlAppBar(
        title: strings.menuShared,
        showBackButton: true,
        actions: <Widget>[
          RlIconButton(
            icon: const RlGlyph(RlGlyphs.search),
            semanticLabel: strings.driversFindTitle,
            onPressed: find,
          ),
        ],
      ),
      body: RlPageWidth(
        child: PagedScroll<SharedSession>(
          list: empty ? null : list,
          onRefresh: controller.refresh,
          onLoadMore: controller.loadMore,
          slivers: <Widget>[
            if (sessions.hasError)
              RlSliverScreenCenter(
                child: RlFailureState(
                  error: sessions.error,
                  onRetry: controller.refresh,
                ),
              )
            else if (empty)
              RlSliverScreenCenter(
                child: RlEmptyState(
                  glyph: RlGlyphs.stopwatch,
                  title: strings.sharedEmptyTitle,
                  message: strings.sharedEmptyBody,
                  actionLabel: strings.driversFindTitle,
                  onAction: find,
                ),
              )
            else
              const SliverPadding(padding: EdgeInsets.only(top: AppSpacing.lg)),
          ],
          itemBuilder: (BuildContext context, SharedSession shared) =>
              SharedSessionRow(
                key: ValueKey<String>(shared.session.id),
                shared: shared,
                showDriver: true,
              ),
        ),
      ),
    );
  }
}
