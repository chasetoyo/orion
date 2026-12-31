import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/analytics/analytics.dart';
import '../../../services/analytics/analytics_providers.dart';
import '../../../services/analytics/usage_sharing_controller.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/diagnostics/crash_reporter.dart';

/// Passes the driver's choice on to crash reports and usage counts, and ties
/// them to the signed-in account while it is yes.
///
/// By id only. Whoever has the database can look the account up; the reports
/// themselves say nothing about who it is.
final Provider<void> reportedUserProvider = Provider<void>((Ref ref) {
  final String? id = ref.watch(
    currentUserProvider.select((AuthUser? user) => user?.id),
  );
  final bool allowed = ref.watch(usageSharingProvider) ?? false;
  final CrashReporter crashes = ref.watch(crashReporterProvider);
  final Analytics analytics = ref.watch(analyticsProvider);

  crashes.setEnabled(enabled: allowed);
  analytics.setEnabled(enabled: allowed);
  if (!allowed) return;
  crashes.setUser(id);
  analytics.setUser(id);
}, name: 'reportedUser');
