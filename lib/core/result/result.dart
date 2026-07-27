import 'app_failure.dart';

/// A success-or-failure return value.
///
/// Services return `Result<T>` rather than throwing, so call sites are forced
/// to handle the failure branch. Pattern-match it:
///
/// ```dart
/// switch (await auth.signIn(...)) {
///   case Ok<AuthUser>(:final value): _goHome(value);
///   case Err<AuthUser>(:final failure): _showError(failure);
/// }
/// ```
sealed class Result<T> {
  const Result();

  /// Runs [action] and captures any [AppFailure] it throws.
  static Future<Result<T>> guard<T>(Future<T> Function() action) async {
    try {
      return Ok<T>(await action());
    } on AppFailure catch (failure) {
      return Err<T>(failure);
    } catch (error, stackTrace) {
      return Err<T>(UnknownFailure(cause: error, stackTrace: stackTrace));
    }
  }

  bool get isOk => this is Ok<T>;

  bool get isErr => this is Err<T>;

  /// The value, or null when this is an [Err].
  T? get valueOrNull => switch (this) {
    Ok<T>(:final T value) => value,
    Err<T>() => null,
  };

  /// The failure, or null when this is an [Ok].
  AppFailure? get failureOrNull => switch (this) {
    Ok<T>() => null,
    Err<T>(:final AppFailure failure) => failure,
  };

  Result<R> map<R>(R Function(T value) transform) => switch (this) {
    Ok<T>(:final T value) => Ok<R>(transform(value)),
    Err<T>(:final AppFailure failure) => Err<R>(failure),
  };

  R fold<R>(R Function(T value) onOk, R Function(AppFailure failure) onErr) =>
      switch (this) {
        Ok<T>(:final T value) => onOk(value),
        Err<T>(:final AppFailure failure) => onErr(failure),
      };
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);

  final T value;
}

final class Err<T> extends Result<T> {
  const Err(this.failure);

  final AppFailure failure;
}

/// Sugar for services whose success case carries nothing.
typedef VoidResult = Result<void>;
