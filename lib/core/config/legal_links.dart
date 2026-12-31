/// The About section links out rather than rendering these documents in the
/// app, so wording changes never need a release.
///
/// The privacy pages are in `hosting/public`; see `docs/website.md`.
///
/// PLACEHOLDER: [legalNotice] and [termsOfService] point nowhere real yet.
/// Replace each URL with the published document before shipping.
abstract final class LegalLinks {
  static const String legalNotice = 'https://example.com/legal-notice';
  static const String termsOfService = 'https://example.com/terms';
  static const String privacyPolicy = 'https://perseus-b1d4c.web.app/privacy';
  static const String californiaPrivacyNotice =
      'https://perseus-b1d4c.web.app/privacy#california';
}
