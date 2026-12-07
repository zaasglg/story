import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/widgets/finance_summary.dart';
import 'management_repository.dart';

/// Exact decimal minor units; floating point is used only for chart geometry.
BigInt? financeMinorUnits(Object? value) {
  final match = RegExp(r'^(-?)(\d+)(?:\.(\d{1,2}))?$').firstMatch('$value');
  if (match == null) return null;
  final units =
      BigInt.parse(match[2]!) * BigInt.from(100) +
      BigInt.parse((match[3] ?? '').padRight(2, '0'));
  return match[1] == '-' ? -units : units;
}

class FinanceMonth {
  const FinanceMonth(this.month, this.rows);
  final DateTime month;
  final List<Map<String, dynamic>> rows;
}

List<Uri> financeTrendQueries(String reportPath, DateTime now) {
  final uri = Uri.parse(reportPath);
  final from = DateTime.tryParse(uri.queryParameters['date_from'] ?? '');
  final to = DateTime.tryParse(uri.queryParameters['date_to'] ?? '') ?? now;
  final end = DateTime(to.year, to.month);
  final start = DateTime(end.year, end.month - 5);
  final first = from != null && from.isAfter(start)
      ? DateTime(from.year, from.month)
      : start;
  final result = <Uri>[];
  for (
    var month = first;
    !month.isAfter(end);
    month = DateTime(month.year, month.month + 1)
  ) {
    final last = DateTime(month.year, month.month + 1, 0);
    final lower = from != null && from.isAfter(month) ? from : month;
    final upper = to.isBefore(last) ? to : last;
    if (lower.isAfter(upper)) continue;
    result.add(
      Uri(
        path: '/boss/finance',
        queryParameters: {
          ...uri.queryParameters,
          'date_from': lower.toIso8601String().substring(0, 10),
          'date_to': upper.toIso8601String().substring(0, 10),
        },
      ),
    );
  }
  return result;
}

final financeTrendProvider = FutureProvider.autoDispose
    .family<List<FinanceMonth>, String>((ref, path) async {
      final queries = financeTrendQueries(path, DateTime.now());
      return Future.wait(
        queries.map(
          (uri) async => FinanceMonth(
            DateTime.parse(uri.queryParameters['date_from']!),
            await ref.watch(managementListProvider(uri.toString()).future),
          ),
        ),
      );
    });

class FinanceTrend extends ConsumerStatefulWidget {
  const FinanceTrend({required this.path, required this.currencies, super.key});
  final String path;
  final List<String> currencies;
  @override
  ConsumerState<FinanceTrend> createState() => _FinanceTrendState();
}

class _FinanceTrendState extends ConsumerState<FinanceTrend> {
  String? _currency;
  int? _selected;
  @override
  Widget build(BuildContext context) {
    final data = ref.watch(financeTrendProvider(widget.path));
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppText(
            'Динамика финансов',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          AppText(
            'До 6 месяцев · по выбранным фильтрам',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          data.when(
            loading: () => const SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => Column(
              children: [
                const AppText('Не удалось загрузить динамику'),
                TextButton(
                  onPressed: () =>
                      ref.invalidate(financeTrendProvider(widget.path)),
                  child: const AppText('Повторить'),
                ),
              ],
            ),
            data: (months) {
              final currencies = {
                ...widget.currencies,
                for (final month in months)
                  for (final row in month.rows) '${row['currency']}',
              };
              if (currencies.isEmpty || months.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: AppText('Операций за период нет'),
                );
              }
              final currency = currencies.contains(_currency)
                  ? _currency!
                  : currencies.first;
              final values = [
                for (final month in months)
                  month.rows
                      .where((row) => row['currency'] == currency)
                      .firstOrNull,
              ];
              final selected = (_selected ?? months.length - 1).clamp(
                0,
                months.length - 1,
              );
              final row = values[selected];
              final colors = [
                AppColors.primary,
                Theme.of(context).colorScheme.outline,
                AppColors.success,
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (currencies.length > 1)
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        for (final unit in currencies)
                          ChoiceChip(
                            label: Text(unit),
                            selected: unit == currency,
                            onSelected: (_) => setState(() => _currency = unit),
                          ),
                      ],
                    ),
                  Text(currency, style: Theme.of(context).textTheme.labelSmall),
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    height: 180,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return Semantics(
                          label: tr(context, 'Динамика финансов'),
                          child: GestureDetector(
                            onTapDown: (event) => setState(
                              () => _selected =
                                  (event.localPosition.dx /
                                          constraints.maxWidth *
                                          months.length)
                                      .floor()
                                      .clamp(0, months.length - 1),
                            ),
                            child: CustomPaint(
                              size: Size(constraints.maxWidth, 180),
                              painter: _FinanceBars(
                                values: values,
                                colors: colors,
                                months: months
                                    .map(
                                      (m) =>
                                          '${m.month.month.toString().padLeft(2, '0')}.${m.month.year.toString().substring(2)}',
                                    )
                                    .toList(),
                                textStyle: Theme.of(context)
                                    .textTheme
                                    .labelSmall!,
                                direction: Directionality.of(context),
                                selected: selected,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (var i = 0; i < 3; i++)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: colors[i],
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            AppText(
                              ['Доходы', 'Расходы', 'Прибыль'][i],
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    '${months[selected].month.month.toString().padLeft(2, '0')}.${months[selected].month.year}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  for (var i = 0; i < 3; i++)
                    FinanceLine(
                      ['Доходы', 'Расходы', 'Прибыль'][i],
                      row?[[
                            'approved_revenue',
                            'approved_expenses',
                            'net_profit',
                          ][i]] ??
                          '0',
                      currency,
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// One linear scale preserves equal money magnitudes on either side of zero.
({double zero, double pixelsPerUnit}) financeChartScale(
  Iterable<double> values,
  double bottom,
) {
  var positive = 0.0;
  var negative = 0.0;
  for (final value in values) {
    positive = math.max(positive, value);
    negative = math.max(negative, -value);
  }
  final extent = positive + negative;
  if (extent == 0) return (zero: bottom, pixelsPerUnit: 0);
  final scale = math.max(0.0, bottom - 12) / extent;
  return (zero: 12 + positive * scale, pixelsPerUnit: scale);
}

class _FinanceBars extends CustomPainter {
  const _FinanceBars({
    required this.values,
    required this.colors,
    required this.months,
    required this.textStyle,
    required this.direction,
    required this.selected,
  });
  final List<Map<String, dynamic>?> values;
  final List<Color> colors;
  final List<String> months;
  final TextStyle textStyle;
  final TextDirection direction;
  final int selected;
  @override
  void paint(Canvas canvas, Size size) {
    final numbers = [
      for (final row in values)
        [
          for (final field in [
            'approved_revenue',
            'approved_expenses',
            'net_profit',
          ])
            (financeMinorUnits(row?[field] ?? '0') ?? BigInt.zero).toDouble(),
        ],
    ];
    final bottom = size.height - 28;
    final scale = financeChartScale(numbers.expand((v) => v), bottom);
    final zero = scale.zero;
    final cell = size.width / values.length;
    canvas.drawLine(
      Offset(0, zero),
      Offset(size.width, zero),
      Paint()..color = colors[1].withValues(alpha: .25),
    );
    for (var i = 0; i < values.length; i++) {
      final width = math.min(10.0, cell / 5);
      for (var j = 0; j < 3; j++) {
        final value = numbers[i][j];
        final height = value.abs() * scale.pixelsPerUnit;
        final x = cell * (i + .5) + (j - 1.5) * (width + 2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, value < 0 ? zero : zero - height, width, height),
            const Radius.circular(3),
          ),
          Paint()..color = colors[j].withValues(alpha: i == selected ? 1 : .72),
        );
      }
      final label = TextPainter(
        text: TextSpan(
          text: months[i],
          style: textStyle.copyWith(fontSize: 10),
        ),
        textDirection: direction,
      )..layout();
      label.paint(
        canvas,
        Offset(cell * (i + .5) - label.width / 2, bottom + 8),
      );
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _FinanceBars oldDelegate) => true;
}
