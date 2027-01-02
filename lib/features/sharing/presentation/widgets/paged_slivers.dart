import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_activity_dots.dart';
import '../../../../widgets/rl_notice.dart';
import '../../application/paged_list.dart';

/// A scrolling page that ends in a list read a page at a time.
class PagedScroll<T> extends StatelessWidget {
  const PagedScroll({
    required this.list,
    required this.itemBuilder,
    required this.onRefresh,
    required this.onLoadMore,
    this.slivers = const <Widget>[],
    super.key,
  });

  /// Near enough to the end to start on the next page before it is reached.
  static const double _ahead = 600;

  /// Null while there is none to show, and [slivers] says why.
  final PagedList<T>? list;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onLoadMore;

  /// What stands above the list.
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) {
    final PagedList<T>? list = this.list;
    return RefreshIndicator(
      color: context.palette.accent,
      backgroundColor: context.palette.surface,
      onRefresh: onRefresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: (ScrollNotification scroll) {
          // A page that failed waits to be asked for.
          if (list != null &&
              list.failure == null &&
              scroll.metrics.extentAfter < _ahead) {
            unawaited(onLoadMore());
          }
          return false;
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            ...slivers,
            if (list != null) ...<Widget>[
              SliverList.builder(
                itemCount: list.items.length,
                itemBuilder: (BuildContext context, int i) =>
                    itemBuilder(context, list.items[i]),
              ),
              SliverToBoxAdapter(
                child: _Foot(list: list, onLoadMore: onLoadMore),
              ),
            ],
            SliverPadding(
              padding: EdgeInsets.only(
                bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Foot extends StatelessWidget {
  const _Foot({required this.list, required this.onLoadMore});

  final PagedList<Object?> list;
  final Future<void> Function() onLoadMore;

  @override
  Widget build(BuildContext context) {
    final Widget? child = switch (list) {
      PagedList<Object?>(isLoadingMore: true) => const Center(
        child: RlActivityDots(),
      ),
      PagedList<Object?>(:final failure?) => RlNotice(
        message: failure.describe(context.strings),
        actionLabel: list.hasMore ? context.strings.actionTryAgain : null,
        onAction: list.hasMore ? () => unawaited(onLoadMore()) : null,
      ),
      _ => null,
    };
    return child == null
        ? const SizedBox.shrink()
        : Padding(padding: const EdgeInsets.all(AppSpacing.page), child: child);
  }
}
