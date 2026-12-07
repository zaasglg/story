import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/storage/account_scope.dart';
import '../../core/widgets/finance_summary.dart';
import '../../core/widgets/material_month_selector.dart';
import '../auth/data/auth_repository.dart';
import 'management_repository.dart';

final objectFinanceMonthsProvider = FutureProvider.autoDispose
    .family<List<DateTime>, String>((ref, id) async {
      ref.watch(accountScopeProvider);
      final response = await ref
          .watch(apiClientProvider)
          .dio
          .get<List<dynamic>>('/boss/finance/object/$id/months');
      return response.data!
          .map((value) => DateTime.parse(value as String))
          .toList();
    });

class BossObjectFinanceScreen extends ConsumerStatefulWidget {
  const BossObjectFinanceScreen({
    required this.workObject,
    this.initialMonth,
    super.key,
  });
  final Map<String, dynamic> workObject;
  final DateTime? initialMonth;

  @override
  ConsumerState<BossObjectFinanceScreen> createState() =>
      _BossObjectFinanceScreenState();
}

class _BossObjectFinanceScreenState
    extends ConsumerState<BossObjectFinanceScreen> {
  final _scroll = ScrollController();
  DateTime? _selectedMonth;

  @override
  void initState() {
    super.initState();
    _selectedMonth = widget.initialMonth;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(DateTime month) {
    setState(() => _selectedMonth = DateTime(month.year, month.month));
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = '${widget.workObject['id']}';
    final monthsProvider = objectFinanceMonthsProvider(id);
    return Scaffold(
      appBar: AppBar(title: const AppText('Финансы объекта')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.contentWidth),
            child: ref
                .watch(monthsProvider)
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => _ReportError(
                    onRetry: () => ref.invalidate(monthsProvider),
                  ),
                  data: (available) {
                    final anchor = available.isEmpty
                        ? DateTime.now()
                        : available.first;
                    final month =
                        _selectedMonth ?? DateTime(anchor.year, anchor.month);
                    final start = _day(DateTime(month.year, month.month));
                    final end = _day(DateTime(month.year, month.month + 1, 0));
                    final path = Uri(
                      path: '/boss/finance/object/$id',
                      queryParameters: {'date_from': start, 'date_to': end},
                    ).toString();
                    final reportProvider = managementListProvider(path);
                    final operationsProvider = managementListProvider(
                      Uri(
                        path: '/boss/finance/object/$id/operations',
                        queryParameters: {'date_from': start, 'date_to': end},
                      ).toString(),
                    );
                    return RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(monthsProvider);
                        ref.invalidate(reportProvider);
                        ref.invalidate(operationsProvider);
                        await Future.wait([
                          ref.read(monthsProvider.future),
                          ref.read(reportProvider.future),
                          ref.read(operationsProvider.future),
                        ]);
                      },
                      child: CustomScrollView(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.md,
                                    AppSpacing.md,
                                    AppSpacing.md,
                                    0,
                                  ),
                                  child: Text(
                                    '${widget.workObject['name']}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.md,
                                    AppSpacing.sm,
                                    AppSpacing.md,
                                    0,
                                  ),
                                  child: Text(
                                    _objectLocation(widget.workObject),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium,
                                  ),
                                ),
                                MaterialMonthSelector(
                                  value: month,
                                  onChanged: _select,
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: ref
                                      .watch(reportProvider)
                                      .when(
                                        loading: () => const Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                        error: (_, _) => _ReportError(
                                          onRetry: () =>
                                              ref.invalidate(reportProvider),
                                        ),
                                        data: (totals) =>
                                            _ObjectTotals(totals: totals),
                                      ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: ref
                                      .watch(operationsProvider)
                                      .when(
                                        loading: () => const Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                        error: (_, _) => _ReportError(
                                          onRetry: () => ref.invalidate(
                                            operationsProvider,
                                          ),
                                        ),
                                        data: (rows) =>
                                            _OperationsTable(rows: rows),
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SliverToBoxAdapter(
                            child: SizedBox(height: AppSpacing.lg),
                          ),
                        ],
                      ),
                    );
                  },
                ),
          ),
        ),
      ),
    );
  }
}

String _objectLocation(Map<String, dynamic> item) {
  final city = '${item['city_name'] ?? ''}'.trim();
  final address = '${item['address'] ?? ''}'.trim();
  final lower = address.toLowerCase();
  if (city.isEmpty ||
      lower == city.toLowerCase() ||
      lower.startsWith('${city.toLowerCase()},')) {
    return address;
  }
  return [city, if (address.isNotEmpty) address].join(' · ');
}

String _day(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

class _ObjectTotals extends StatelessWidget {
  const _ObjectTotals({required this.totals});
  final List<Map<String, dynamic>> totals;

  @override
  Widget build(BuildContext context) {
    if (totals.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: AppText(
          'За этот месяц нет подтверждённых доходов и расходов.',
          textAlign: TextAlign.center,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in totals)
          FinanceSummary(
            currency: '${row['currency']}',
            title: 'Чистая прибыль',
            value: row['net_profit'],
            negative: (num.tryParse('${row['net_profit']}') ?? 0) < 0,
            explanation:
                'Подтверждённые операции этого объекта за выбранный месяц.',
            children: [
              FinanceLine(
                'Доходы',
                row['approved_revenue'],
                '${row['currency']}',
              ),
              FinanceLine(
                'Расходы',
                row['approved_expenses'],
                '${row['currency']}',
              ),
              ExpenseBreakdown(row: row),
            ],
          ),
        const AppText(
          'Зарплатные начисления не включаются в расходы автоматически.',
        ),
      ],
    );
  }
}

class _ReportError extends StatelessWidget {
  const _ReportError({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppText('Не удалось загрузить отчёт'),
          const SizedBox(height: AppSpacing.sm),
          FilledButton(onPressed: onRetry, child: const AppText('Повторить')),
        ],
      ),
    ),
  );
}

class _OperationsTable extends StatelessWidget {
  const _OperationsTable({required this.rows});
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    const categories = {
      'salary': 'Зарплата',
      'bonus': 'Бонусы',
      'material': 'Материалы',
      'transport': 'Транспорт',
      'equipment': 'Оборудование',
      'accommodation': 'Проживание',
      'food': 'Питание',
      'fuel': 'Топливо',
      'other': 'Прочее',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(
          'Подробный отчёт',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.sm),
        if (rows.isEmpty)
          const AppText('За выбранный месяц нет подтверждённых операций.')
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: AppText('Дата')),
                DataColumn(label: AppText('Операция')),
                DataColumn(label: AppText('Категория')),
                DataColumn(label: AppText('Комментарий')),
                DataColumn(label: AppText('Сумма'), numeric: true),
              ],
              rows: [
                for (final row in rows)
                  DataRow(
                    cells: [
                      DataCell(
                        Text('${row['date']}'.split('-').reversed.join('.')),
                      ),
                      DataCell(
                        AppText(row['kind'] == 'income' ? 'Доход' : 'Расход'),
                      ),
                      DataCell(
                        row['kind'] == 'expense'
                            ? AppText(categories[row['category']] ?? 'Прочее')
                            : AppText(
                                row['category'] == 'contract'
                                    ? 'Оплата по договору'
                                    : '${row['category']}',
                              ),
                      ),
                      DataCell(
                        SizedBox(
                          width: 180,
                          child: Text(
                            '${row['comment'] ?? '—'}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          financeAmount(row['amount'], '${row['currency']}'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
