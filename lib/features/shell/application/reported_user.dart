import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/analytics/analytics_providers.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/diagnostics/crash_reporter.dart';

/// Ties crash reports and usage counts to the signed-in account, and unties
/// them on sign-out.
///
/// By id only. Whoever has the database can look the account up; the reports
/// themselves say nothing about who it is.
final Provider<void> reportedUserProvider = Provider<void>((Ref ref) {
  final String? id = ref.watch(
    currentUserProvider.select((AuthUser? user) => user?.id),
  );
  ref.watch(crashReporterProvider).setUser(id);
  ref.watch(analyticsProvider).setUser(id);
}, name: 'reportedUser');
