import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/core/widgets/finance_summary.dart';
import 'package:m1917/features/home/finance_trend.dart';

void main() {
  test('positive and negative money share one linear chart scale', () {
    final scale = financeChartScale([100, -100, 50], 152);
    expect(scale.pixelsPerUnit, .7);
    expect(scale.zero, 82);
    expect(100 * scale.pixelsPerUnit, (-100).abs() * scale.pixelsPerUnit);
    expect(scale.zero - 100 * scale.pixelsPerUnit, 12);
    expect(scale.zero + 100 * scale.pixelsPerUnit, 152);
    final uneven = financeChartScale([300, -100], 152);
    expect(uneven.zero, 117);
    expect(100 * uneven.pixelsPerUnit, 35);
    expect(financeChartScale([0, 0], 152).pixelsPerUnit, 0);
  });

  test(
    'trend queries are bounded, clipped and preserve city/object filters',
    () {
      final queries = financeTrendQueries(
        '/boss/finance?date_from=2026-08-18&date_to=2026-10-12&city_id=c&object_id=o',
        DateTime(2026, 11, 4),
      );
      expect(queries, hasLength(3));
      expect(queries.first.queryParameters, {
        'date_from': '2026-08-18',
        'date_to': '2026-08-31',
        'city_id': 'c',
        'object_id': 'o',
      });
      expect(queries.last.queryParameters['date_to'], '2026-10-12');
      expect(
        financeTrendQueries('/boss/finance', DateTime(2026, 11, 4)),
        hasLength(6),
      );
    },
  );
  test('minor units and formatted negative money remain exact beyond double precision', () {
    expect(
      financeMinorUnits('-9007199254740993.27'),
      -BigInt.parse('900719925474099327'),
    );
    expect(
      financeAmount('-9007199254740993.27', 'KZT'),
      '-9\u00a0007\u00a0199\u00a0254\u00a0740\u00a0993,27\u00a0₸',
    );
    expect(financeAmount('1.999', 'RUB'), '2,00\u00a0₽');
    expect(financeMinorUnits('bad'), isNull);
  });
}
