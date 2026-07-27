import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'link_service.dart';
import 'url_launcher_link_service.dart';

/// **The swap point.** Overridden in tests with a fake that records the URL
/// instead of reaching a platform channel.
final Provider<LinkService> linkServiceProvider = Provider<LinkService>(
  (Ref ref) => const UrlLauncherLinkService(),
  name: 'linkService',
);
