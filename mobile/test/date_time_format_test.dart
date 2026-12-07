import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/core/localization/date_time_format.dart';

void main() {
  test('API temporal values are presented without ISO syntax', () {
    expect(
      formatDateTimeValue('2026-10-08T10:00:00+05:00'),
      '08.10.2026, 10:00',
    );
    expect(formatTemporalValue('2026-12-10'), '10.12.2026');
    expect(formatTemporalValue('19:00:00'), '19:00');
    expect(formatTemporalValue(null), '—');
  });
}
