import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/finance_summary.dart';
import 'admin_form.dart';
import 'admin_resources.dart';
import 'management_repository.dart';

class WorkerSalaryTab extends ConsumerStatefulWidget {
  const WorkerSalaryTab({required this.workerId, super.key});
  final String workerId;

  @override
  ConsumerState<WorkerSalaryTab> createState() => _WorkerSalaryTabState();
}

class _WorkerSalaryTabState extends ConsumerState<WorkerSalaryTab> {
  int pages = 1;
  String path(int page) =>
      '/admin/salary-ledger?worker_user_id=${widget.workerId}&limit=25&offset=${page * 25}';

  void refresh() {
    for (var i = 0; i < pages; i++) {
      ref.invalidate(managementListProvider(path(i)));
    }
  }

  Future<void> change(Map<String, dynamic> item) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminForm(
          title: 'Запрос на изменение зарплаты',
          submitLabel: 'Отправить на одобрение',
          description: 'До одобрения руководителя действует прежняя сумма.',
          endpoint: '/admin/salary-ledger/${item['id']}/change-requests',
          idempotent: true,
          lockedFields: const {'expected_amount'},
          fixedValues: {'expected_revision': item['expected_revision']},
          initial: {'expected_amount': item['amount']},
          fields: const [
            AdminField(
              'expected_amount',
              'Текущая сумма',
              kind: AdminFieldKind.number,
              min: 0,
            ),
            AdminField(
              'new_amount',
              'Новая сумма',
              kind: AdminFieldKind.number,
              min: 0,
            ),
            AdminField('reason', 'Причина изменения', maxLength: 2000),
          ],
        ),
      ),
    );
    if (saved == true && mounted) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final results = [
      for (var i = 0; i < pages; i++)
        ref.watch(managementListProvider(path(i))),
    ];
    final rows = [for (final result in results) ...?result.value];
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: AppText(
                    'Начисленная зарплата',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: refresh,
                  tooltip: 'Обновить',
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const AppText(
              'По расчётным месяцам. Одобренное начисление не означает, что деньги выплачены.',
            ),
            const SizedBox(height: AppSpacing.md),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      MaterialLocalizations.of(context)
                          .formatMonthYear(DateTime.parse('${row['period']}')),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      financeAmount(row['amount'], '${row['currency']}'),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    AppText(
                      row['status'] == 'PENDING_BOSS'
                          ? 'Изменение ожидает одобрения'
                          : 'Одобрено',
                    ),
                    if (row['status'] != 'PENDING_BOSS')
                      TextButton(
                        onPressed: () => change(row),
                        child: const AppText('Запросить изменение'),
                      ),
                    const Divider(),
                  ],
                ),
              ),
            if (results.any((result) => result.isLoading))
              const Center(child: CircularProgressIndicator())
            else if (results.any((result) => result.hasError))
              TextButton(
                onPressed: refresh,
                child: const AppText(
                  'Не удалось загрузить зарплату. Повторить',
                ),
              )
            else if (rows.isEmpty)
              const AppText('Начислений пока нет')
            else if (results.last.value!.length == 25)
              TextButton(
                onPressed: () => setState(() => pages++),
                child: const AppText('Показать ещё'),
              ),
          ],
        ),
      ),
    );
  }
}
