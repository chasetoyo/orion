import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:orion/core/localization/date_formatting.dart';
import 'package:orion/services/api/models/json.dart';

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  test('a session date is day first', () {
    final DateTime date = DateTime(2026, 12, 23);
    expect(DateFormatting.sessionDate(date, 'en'), '23 Dec 2026');
    expect(DateFormatting.dayMonth(date, 'en'), '23 Dec');
  });

  test('a clock follows the phone, 12 or 24 hour', () {
    final DateTime time = DateTime(2026, 12, 23, 14, 5, 9);
    String minutes({required bool use24Hour}) =>
        DateFormatting.clockTime(time, 'en', use24Hour: use24Hour);
    String seconds({required bool use24Hour}) =>
        DateFormatting.clockTimeSeconds(time, 'en', use24Hour: use24Hour);

    expect(minutes(use24Hour: true), '14:05');
    expect(minutes(use24Hour: false), '2:05 PM');
    expect(seconds(use24Hour: true), '14:05:09');
    expect(seconds(use24Hour: false), '2:05:09 PM');
  });

  test('server times are read as the same instant, in local time', () {
    for (final String sent in <String>[
      '2026-12-23T20:30:00Z',
      '2026-12-23T12:30:00-08:00',
    ]) {
      final DateTime read = <String, Object?>{
        'started_at': sent,
      }.dateTimeOrNull('started_at')!;
      expect(read.isUtc, isFalse);
      expect(read.toUtc(), DateTime.utc(2026, 12, 23, 20, 30));
    }
  });
}
