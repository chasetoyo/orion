/// Build-time configuration.
///
/// Values come from `--dart-define` (or `--dart-define-from-file`) so nothing
/// environment-specific is compiled in from source control. The defaults below
/// are **placeholders** — see `README.md` for the fill-in checklist.
///
/// ```sh
/// flutter run --dart-define-from-file=config/dev.json
/// ```
class AppConfig {
  const AppConfig({
    required this.environment,
    required this.apiBaseUrl,
    required this.connectTimeout,
    required this.receiveTimeout,
    required this.firebaseAuthEmulatorHost,
    required this.mapboxToken,
    required this.clarityProjectId,
  });

  /// Reads the ambient configuration supplied at build time.
  factory AppConfig.fromEnvironment() {
    return AppConfig(
      environment: AppEnvironment.fromName(
        const String.fromEnvironment('ENVIRONMENT', defaultValue: 'dev'),
      ),
      apiBaseUrl: const String.fromEnvironment(
        'API_BASE_URL',
        // Placeholder: Perseus running locally. Android emulators reach the
        // host machine on 10.0.2.2 rather than localhost.
        defaultValue: 'http://10.0.2.2:8080',
      ),
      connectTimeout: const Duration(
        milliseconds: int.fromEnvironment(
          'API_CONNECT_TIMEOUT_MS',
          defaultValue: 5000,
        ),
      ),
      receiveTimeout: const Duration(
        milliseconds: int.fromEnvironment(
          'API_RECEIVE_TIMEOUT_MS',
          defaultValue: 5000,
        ),
      ),
      // Empty string disables the emulator. Format: "host:port".
      firebaseAuthEmulatorHost: const String.fromEnvironment(
        'FIREBASE_AUTH_EMULATOR_HOST',
      ),
      mapboxToken: const String.fromEnvironment('MAPBOX_TOKEN'),
      clarityProjectId: const String.fromEnvironment('CLARITY_PROJECT_ID'),
    );
  }

  /// The longest a driver waits on a server before being told it isn't there.
  ///
  /// For waits [connectTimeout] doesn't cover: the identity provider's SDK,
  /// which holds on for up to a minute, and a check made of several calls.
  static const Duration longestWait = Duration(seconds: 10);

  final AppEnvironment environment;

  /// Root of the Perseus API, without a trailing slash. Paths are versioned by
  /// the endpoint constants, not here.
  final String apiBaseUrl;

  /// How long an ordinary call may take.
  ///
  /// Five seconds, because almost every request this app makes is a small
  /// JSON document and a driver in a paddock with one bar is better told
  /// quickly that it didn't work than left watching a spinner for half a
  /// minute — especially now that the screens which matter offline answer
  /// from a cache the moment the attempt gives up. The handful of calls that
  /// genuinely move a lot of data ask for more per request; see
  /// `services/api/api_timeouts.dart`.
  final Duration connectTimeout;
  final Duration receiveTimeout;

  /// Firebase Auth emulator address in "host:port" format, or empty to use
  /// the production endpoint. Honoured in every build mode, including
  /// release — a release build with this set still points at the emulator.
  final String firebaseAuthEmulatorHost;

  /// Public Mapbox token for the replay's satellite imagery. Empty leaves
  /// replays on the ordinary map.
  final String mapboxToken;

  /// The Microsoft Clarity project that recordings go to. Empty records
  /// nothing.
  final String clarityProjectId;

  bool get isProduction => environment == AppEnvironment.prod;
}

enum AppEnvironment {
  dev,
  staging,
  prod;

  static AppEnvironment fromName(String name) {
    return AppEnvironment.values.firstWhere(
      (AppEnvironment e) => e.name == name.toLowerCase(),
      orElse: () => AppEnvironment.dev,
    );
  }
}
