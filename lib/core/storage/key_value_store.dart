import 'package:shared_preferences/shared_preferences.dart';

/// Small persistence surface for user preferences.
///
/// Kept behind an interface for the same reason as auth and http: the backing
/// store (shared_preferences today, secure storage or drift tomorrow) should
/// not leak into features.
abstract interface class KeyValueStore {
  String? getString(String key);

  Future<void> setString(String key, String value);

  bool? getBool(String key);

  Future<void> setBool(String key, {required bool value});

  Future<void> remove(String key);
}

/// [SharedPreferences]-backed implementation.
class SharedPreferencesStore implements KeyValueStore {
  const SharedPreferencesStore(this._prefs);

  /// Loads the underlying preferences. Call once during bootstrap.
  static Future<SharedPreferencesStore> open() async {
    return SharedPreferencesStore(await SharedPreferences.getInstance());
  }

  final SharedPreferences _prefs;

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);

  @override
  bool? getBool(String key) => _prefs.getBool(key);

  @override
  Future<void> setBool(String key, {required bool value}) =>
      _prefs.setBool(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

/// In-memory implementation for tests and previews.
class InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, Object> _values = <String, Object>{};

  @override
  String? getString(String key) => _values[key] as String?;

  @override
  Future<void> setString(String key, String value) async =>
      _values[key] = value;

  @override
  bool? getBool(String key) => _values[key] as bool?;

  @override
  Future<void> setBool(String key, {required bool value}) async =>
      _values[key] = value;

  @override
  Future<void> remove(String key) async => _values.remove(key);
}
