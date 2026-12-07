import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/employee_photo.dart';
import '../../core/widgets/finance_summary.dart';
import '../../core/widgets/material_month_selector.dart';
import '../../core/widgets/material_select_field.dart';
import 'management_repository.dart';
import 'worker_details_screen.dart';

int payrollMinor(Object? value) {
  final match = RegExp(r'^(-?)(\d+)(?:\.(\d+))?$').firstMatch('$value');
  if (match == null) return 0;
  return (int.parse(match[2]!) * 100 +
          int.parse((match[3] ?? '').padRight(2, '0').substring(0, 2))) *
      (match[1] == '-' ? -1 : 1);
}

String payrollMoney(int minor, String currency) => financeAmount(
  '${minor < 0 ? '-' : ''}${minor.abs() ~/ 100}.${(minor.abs() % 100).toString().padLeft(2, '0')}',
  currency,
);

class AdminPayrollScreen extends ConsumerStatefulWidget {
  const AdminPayrollScreen({super.key});
  @override
  ConsumerState<AdminPayrollScreen> createState() => _AdminPayrollScreenState();
}

class _AdminPayrollScreenState extends ConsumerState<AdminPayrollScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  String currency = 'RUB';
  String search = '';
  int filter = 0;
  String get path =>
      '/admin/payroll?period=${month.year}-${month.month.toString().padLeft(2, '0')}-01';

  Future<void> refresh() async {
    ref.invalidate(managementListProvider(path));
    ref.invalidate(managementListProvider('/admin/workers'));
    await ref.read(managementListProvider(path).future);
  }

  @override
  Widget build(BuildContext context) {
    final payroll = ref.watch(managementListProvider(path));
    final workers = ref.watch(managementListProvider('/admin/workers'));
    final entries = {
      for (final row in payroll.value ?? <Map<String, dynamic>>[])
        if (row['currency'] == currency) '${row['worker_user_id']}': row,
    };
    final currencies = {
      'RUB',
      currency,
      for (final row in payroll.value ?? <Map<String, dynamic>>[])
        '${row['currency']}',
    };
    final employees = (workers.value ?? <Map<String, dynamic>>[]).where((
      worker,
    ) {
      final row = entries['${worker['id']}'];
      final remaining = payrollMinor(row?['remaining']);
      final paid =
          payrollMinor(row?['payment']) + payrollMinor(row?['advance']);
      return '${worker['full_name']} ${worker['employee_id'] ?? ''}'
              .toLowerCase()
              .contains(search.toLowerCase()) &&
          (filter == 0 ||
              filter == 1 && remaining > 0 ||
              filter == 2 && paid > 0 && remaining <= 0);
    }).toList();
    final accrued = entries.values.fold<int>(
      0,
      (sum, row) => sum + payrollMinor(row['monthly_pay']),
    );
    final paid = entries.values.fold<int>(
      0,
      (sum, row) =>
          sum + payrollMinor(row['payment']) + payrollMinor(row['advance']),
    );
    final remaining = entries.values.fold<int>(
      0,
      (sum, row) => sum + payrollMinor(row['remaining']),
    );
    final error = payroll.hasError || workers.hasError;
    final loading = payroll.isLoading || workers.isLoading;
    return Column(
      children: [
        MaterialMonthSelector(
          value: month,
          onChanged: (value) => setState(() => month = value),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: ListView.builder(
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount:
                  1 +
                  (loading || error
                      ? 1
                      : employees.isEmpty
                      ? 1
                      : employees.length),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MaterialSelectField<String>(
                        initialValue: currency,
                        decoration: const InputDecoration(labelText: 'Валюта'),
                        items: [
                          for (final value in currencies)
                            DropdownMenuItem(value: value, child: Text(value)),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => currency = value);
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _PayrollTotal(
                        label: 'Начислено',
                        value: loading || error
                            ? '—'
                            : payrollMoney(accrued, currency),
                        icon: LucideIcons.wallet,
                        color: AppColors.success,
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: _PayrollTotal(
                              label: 'Выплачено',
                              value: loading || error
                                  ? '—'
                                  : payrollMoney(paid, currency),
                              icon: LucideIcons.circleCheck,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: _PayrollTotal(
                              label: 'Осталось',
                              value: loading || error
                                  ? '—'
                                  : payrollMoney(remaining, currency),
                              icon: LucideIcons.clock,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const AppText(
                        'Только одобренные начисления. Выплачено включает авансы. Суммы показаны в выбранной валюте.',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        decoration: const InputDecoration(
                          hintText: 'Поиск сотрудника',
                          prefixIcon: Icon(LucideIcons.search),
                        ),
                        onChanged: (value) => setState(() => search = value),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          for (final entry in const {
                            0: 'Все',
                            1: 'К выплате',
                            2: 'Выплачено',
                          }.entries)
                            ChoiceChip(
                              label: AppText(entry.value),
                              selected: filter == entry.key,
                              onSelected: (_) =>
                                  setState(() => filter = entry.key),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  );
                }
                if (loading) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (error) {
                  return TextButton(
                    onPressed: refresh,
                    child: const AppText(
                      'Не удалось загрузить расчёт. Повторить',
                    ),
                  );
                }
                if (employees.isEmpty) {
                  return const AppText('Сотрудники не найдены');
                }
                final worker = employees[index - 1];
                final row = entries['${worker['id']}'];
                final balance = payrollMinor(row?['remaining']);
                final name = '${worker['full_name']}';
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Material(
                    color: Theme.of(context).colorScheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      key: ValueKey('payroll_worker_${worker['id']}'),
                      leading: ClipOval(
                        child: SizedBox.square(
                          dimension: AppSizes.employeeAvatar,
                          child: EmployeePhoto(
                            url: worker['photo_url'] as String?,
                            fallback: ColoredBox(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer,
                              child: Center(
                                child: Text(
                                  name.isEmpty ? '?' : name.characters.first,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      title: Text(name),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${worker['brigade_name'] ?? 'Без бригады'} · ${worker['city'] ?? ''}',
                          ),
                          Text(
                            row == null
                                ? 'Нет начислений'
                                : balance > 0
                                ? 'К выплате: ${payrollMoney(balance, currency)}'
                                : balance < 0
                                ? 'Переплата: ${payrollMoney(-balance, currency)}'
                                : 'Расчёт закрыт',
                          ),
                          if (row != null)
                            Text(
                              'Начислено: ${payrollMoney(payrollMinor(row['monthly_pay']), currency)}',
                            ),
                        ],
                      ),
                      trailing: const Icon(LucideIcons.chevronRight),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => WorkerDetailsScreen(
                              worker: worker,
                              canEdit: true,
                            ),
                          ),
                        );
                        if (mounted) await refresh();
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _PayrollTotal extends StatelessWidget {
  const _PayrollTotal({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: AppSpacing.lg),
        const SizedBox(height: AppSpacing.sm),
        AppText(label, style: Theme.of(context).textTheme.bodySmall),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}
