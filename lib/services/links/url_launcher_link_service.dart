import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart' as launcher;

import 'link_service.dart';

/// [LinkService] backed by `package:url_launcher`.
///
/// The only file in the app allowed to import it.
class UrlLauncherLinkService implements LinkService {
  const UrlLauncherLinkService();

  @override
  Future<bool> open(Uri url) async {
    try {
      // External, not an in-app webview: legal documents live outside the
      // app on purpose, so a change to their wording never needs a release.
      return await launcher.launchUrl(
        url,
        mode: launcher.LaunchMode.externalApplication,
      );
    } catch (error) {
      debugPrint('RaceLine: could not open $url: $error');
      return false;
    }
  }
}
