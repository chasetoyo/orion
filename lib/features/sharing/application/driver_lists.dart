import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/result.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/sharing_api.dart';
import 'drivers.dart';
import 'paged_list.dart';

/// The lists of drivers this one has.
enum DriverListKind { followers, following, requests, blocked }

class DriverListController
    extends PagedListController<ApiDriver, DriverListKind> {
  @override
  Future<Result<ApiPage<ApiDriver>>> fetch(int offset) async {
    final SharingApi api = ref.read(sharingApiProvider);
    final Result<ApiPage<ApiDriver>> page = await switch (arg) {
      DriverListKind.followers => api.followers(offset: offset),
      DriverListKind.following => api.following(offset: offset),
      DriverListKind.requests => api.requests(offset: offset),
      DriverListKind.blocked => api.blocked(),
    };
    if (page case Ok<ApiPage<ApiDriver>>(:final ApiPage<ApiDriver> value)) {
      ref.read(driversProvider.notifier).adopt(value.items);
    }
    return page;
  }

  @override
  String idOf(ApiDriver item) => item.id;
}

final AutoDisposeAsyncNotifierProviderFamily<
  DriverListController,
  PagedList<ApiDriver>,
  DriverListKind
>
driverListProvider = AsyncNotifierProvider.autoDispose
    .family<DriverListController, PagedList<ApiDriver>, DriverListKind>(
      DriverListController.new,
      name: 'driverList',
    );
