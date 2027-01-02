import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/models/api_driver.dart';

/// As much of a long list as has been read.
@immutable
class PagedList<T> {
  const PagedList({
    required this.items,
    required this.total,
    this.isLoadingMore = false,
    this.failure,
  });

  final List<T> items;

  /// How many there are on the server.
  final int total;

  final bool isLoadingMore;

  /// Why the last page, or the last refresh, didn't come. What is here stays.
  final AppFailure? failure;

  bool get hasMore => items.length < total;
}

/// A list the server hands out a page at a time.
abstract class PagedListController<T, Arg>
    extends AutoDisposeFamilyAsyncNotifier<PagedList<T>, Arg> {
  /// Bumped whenever the list starts over, so a page asked for before that
  /// isn't added to what came after.
  int _generation = 0;

  Future<Result<ApiPage<T>>> fetch(int offset);

  String idOf(T item);

  @override
  Future<PagedList<T>> build(Arg arg) {
    _generation++;
    ref.onDispose(() => _generation++);
    return _first();
  }

  Future<PagedList<T>> _first() async => switch (await fetch(0)) {
    Ok<ApiPage<T>>(:final ApiPage<T> value) => PagedList<T>(
      items: value.items,
      total: value.total,
    ),
    Err<ApiPage<T>>(:final AppFailure failure) => throw failure,
  };

  /// Reads the list again from the top, keeping what is here if that fails.
  Future<void> refresh() async {
    final int generation = ++_generation;
    try {
      final PagedList<T> fresh = await _first();
      if (generation == _generation) state = AsyncData<PagedList<T>>(fresh);
    } on AppFailure catch (failure, stackTrace) {
      if (generation != _generation) return;
      final PagedList<T>? held = state.valueOrNull;
      // A profile that closed or a driver who is gone: what is here is no
      // longer theirs to read.
      state = held == null || failure is NotFoundFailure
          ? AsyncError<PagedList<T>>(failure, stackTrace)
          : AsyncData<PagedList<T>>(
              PagedList<T>(
                items: held.items,
                total: held.total,
                failure: failure,
              ),
            );
    }
  }

  Future<void> loadMore() async {
    final PagedList<T>? held = state.valueOrNull;
    if (held == null || held.isLoadingMore || !held.hasMore) return;
    final int generation = _generation;
    state = AsyncData<PagedList<T>>(
      PagedList<T>(items: held.items, total: held.total, isLoadingMore: true),
    );
    final Result<ApiPage<T>> next = await fetch(held.items.length);
    if (generation != _generation) return;
    final List<T> items = state.requireValue.items;
    state = AsyncData<PagedList<T>>(switch (next) {
      Ok<ApiPage<T>>(:final ApiPage<T> value) => () {
        // The list can move between two pages, which repeats a row.
        final Set<String> known = items.map(idOf).toSet();
        final List<T> all = <T>[
          ...items,
          for (final T item in value.items)
            if (known.add(idOf(item))) item,
        ];
        return PagedList<T>(
          items: all,
          // An empty page is the end, whatever the count says.
          total: value.items.isEmpty ? all.length : value.total,
        );
      }(),
      Err<ApiPage<T>>(:final AppFailure failure) => PagedList<T>(
        items: items,
        total: held.total,
        failure: failure,
      ),
    });
  }

  /// Takes out one the driver just dealt with, without asking again.
  void remove(String id) {
    final PagedList<T>? held = state.valueOrNull;
    if (held == null) return;
    final List<T> left = <T>[
      for (final T item in held.items)
        if (idOf(item) != id) item,
    ];
    if (left.length == held.items.length) return;
    state = AsyncData<PagedList<T>>(
      PagedList<T>(items: left, total: held.total - 1, failure: held.failure),
    );
  }
}
