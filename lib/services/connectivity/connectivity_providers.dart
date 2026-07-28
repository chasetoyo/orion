import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connectivity_plus_service.dart';
import 'connectivity_service.dart';

/// **The swap point.** Overridden in tests with a fake, so no widget test
/// reaches a platform channel.
final Provider<ConnectivityService> connectivityServiceProvider =
    Provider<ConnectivityService>(
      (Ref ref) => const ConnectivityPlusService(),
      name: 'connectivityService',
    );
