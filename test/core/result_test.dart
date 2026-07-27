import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/result/app_failure.dart';
import 'package:orion/core/result/result.dart';

void main() {
  group('Result', () {
    test('Ok exposes its value and no failure', () {
      const Result<int> result = Ok<int>(7);

      expect(result.isOk, isTrue);
      expect(result.valueOrNull, 7);
      expect(result.failureOrNull, isNull);
    });

    test('Err exposes its failure and no value', () {
      const Result<int> result = Err<int>(NetworkFailure());

      expect(result.isErr, isTrue);
      expect(result.valueOrNull, isNull);
      expect(result.failureOrNull, isA<NetworkFailure>());
    });

    test('map transforms Ok and passes Err through untouched', () {
      expect(const Ok<int>(2).map<int>((int v) => v * 2).valueOrNull, 4);

      const Err<int> err = Err<int>(TimeoutFailure());
      final Result<String> mapped = err.map<String>((int v) => '$v');
      expect(mapped.failureOrNull, same(err.failure));
    });

    test('fold selects the matching branch', () {
      expect(
        const Ok<int>(1).fold<String>((int v) => 'ok', (_) => 'err'),
        'ok',
      );
      expect(
        const Err<int>(
          UnknownFailure(),
        ).fold<String>((int v) => 'ok', (AppFailure _) => 'err'),
        'err',
      );
    });

    group('guard', () {
      test('wraps a returned value in Ok', () async {
        final Result<int> result = await Result.guard<int>(() async => 3);
        expect(result.valueOrNull, 3);
      });

      test('captures a thrown AppFailure as-is', () async {
        final Result<int> result = await Result.guard<int>(
          () async => throw const NotFoundFailure(),
        );
        expect(result.failureOrNull, isA<NotFoundFailure>());
      });

      test('wraps an unexpected error as UnknownFailure', () async {
        final Result<int> result = await Result.guard<int>(
          () async => throw StateError('boom'),
        );
        expect(result.failureOrNull, isA<UnknownFailure>());
        expect(result.failureOrNull?.cause, isA<StateError>());
      });
    });
  });
}
