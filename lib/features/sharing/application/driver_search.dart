import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/sharing_api.dart';
import 'drivers.dart';

/// The username in a search field: no spaces around it, and no "@".
String searchedUsername(String typed) {
  final String trimmed = typed.trim();
  return trimmed.startsWith('@') ? trimmed.substring(1) : trimmed;
}

/// Drivers by username. Null while there is too little to look up.
///
/// Waits for the typing to stop, so a name is one request and not one a letter.
final AutoDisposeFutureProviderFamily<List<ApiDriver>?, String>
driverSearchProvider = FutureProvider.autoDispose
    .family<List<ApiDriver>?, String>((Ref ref, String username) async {
      if (username.length < SharingApi.minSearchLength) return null;
      bool left = false;
      ref.onDispose(() => left = true);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (left) return null;
      final Result<List<ApiDriver>> found = await ref
          .read(sharingApiProvider)
          .search(username);
      switch (found) {
        case Ok<List<ApiDriver>>(:final List<ApiDriver> value):
          if (!left) ref.read(driversProvider.notifier).adopt(value);
          return value;
        case Err<List<ApiDriver>>(:final AppFailure failure):
          throw failure;
      }
    }, name: 'driverSearch');
