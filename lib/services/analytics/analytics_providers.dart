import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'analytics.dart';

/// Overridden in `bootstrap.dart` in builds that report.
final Provider<Analytics> analyticsProvider = Provider<Analytics>(
  (Ref ref) => const NoAnalytics(),
  name: 'analytics',
);
