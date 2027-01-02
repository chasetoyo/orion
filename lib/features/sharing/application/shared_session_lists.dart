import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/result.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/models/api_shared_session.dart';
import '../../../services/api/sharing_api.dart';
import 'drivers.dart';
import 'paged_list.dart';
import 'shared_layouts.dart';
import 'shared_session.dart';

/// Other drivers' sessions: one driver's, or with null those of everyone
/// followed and those shared by name.
class SharedSessionListController
    extends PagedListController<SharedSession, String?> {
  @override
  Future<Result<ApiPage<SharedSession>>> fetch(int offset) async {
    final SharingApi api = ref.read(sharingApiProvider);
    final Result<ApiSharedSessionPage> page = await switch (arg) {
      final String driverId => api.driverSessions(driverId, offset: offset),
      null => api.feed(offset: offset),
    };
    return page.map((ApiSharedSessionPage value) {
      ref.read(sharedLayoutsProvider.notifier).add(value.layouts);
      ref.read(driversProvider.notifier).adopt(<ApiDriver>[
        for (final ApiSharedSession s in value.sessions) s.driver,
      ]);
      final Map<String, ApiSharedLayout> layouts = <String, ApiSharedLayout>{
        for (final ApiSharedLayout l in value.layouts) l.id: l,
      };
      return (
        items: <SharedSession>[
          for (final ApiSharedSession s in value.sessions)
            SharedSession(
              driver: s.driver,
              session: sharedSessionFrom(s, layouts[s.trackConfigId]),
              sharedWithYou: s.sharedWithYou,
            ),
        ],
        total: value.totalCount,
      );
    });
  }

  @override
  String idOf(SharedSession item) => item.session.id;
}

final AutoDisposeAsyncNotifierProviderFamily<
  SharedSessionListController,
  PagedList<SharedSession>,
  String?
>
sharedSessionListProvider = AsyncNotifierProvider.autoDispose
    .family<SharedSessionListController, PagedList<SharedSession>, String?>(
      SharedSessionListController.new,
      name: 'sharedSessionList',
    );
