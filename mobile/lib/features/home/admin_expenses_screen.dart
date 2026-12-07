import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/material_month_selector.dart';
import 'admin_form.dart';
import 'admin_payroll_screen.dart' show payrollMinor, payrollMoney;
import 'admin_resource_screen.dart';
import 'admin_resources.dart';
import 'management_repository.dart';

class AdminExpensesScreen extends ConsumerStatefulWidget {
  const AdminExpensesScreen({super.key});
  @override
  ConsumerState<AdminExpensesScreen> createState() =>
      _AdminExpensesScreenState();
}

class _AdminExpensesScreenState extends ConsumerState<AdminExpensesScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  String get query => Uri(
    queryParameters: {
      'date_from': '${month.year}-${month.month.toString().padLeft(2, '0')}-01',
      'date_to': DateTime(
        month.year,
        month.month + 1,
        0,
      ).toIso8601String().substring(0, 10),
    },
  ).query;
  String get path => '/admin/expenses-summary?$query';

  Future<void> add() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminForm(
          title: 'Добавить расход',
          fields: adminResources['/admin/expenses']!.fields,
          endpoint: '/admin/expenses',
          initial: const {},
          description:
              'Расход сохранится как черновик. Подтверждает руководитель.',
        ),
      ),
    );
    if (saved == true && mounted) ref.invalidate(managementListProvider(path));
  }

  Future<void> records([String? category]) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: AppText(
              category == null ? 'Все расходы' : adminValue(category),
            ),
          ),
          body: AdminResourceScreen(
            resource: adminResources['/admin/expenses']!,
            query: '?$query${category == null ? '' : '&category=$category'}',
          ),
        ),
      ),
    );
    if (mounted) ref.invalidate(managementListProvider(path));
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(managementListProvider(path));
    return Column(
      children: [
        MaterialMonthSelector(
          value: month,
          onChanged: (value) => setState(() => month = value),
        ),
        Expanded(
          child: result.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: TextButton(
                onPressed: () => ref.invalidate(managementListProvider(path)),
                child: const AppText('Не удалось загрузить расходы. Повторить'),
              ),
            ),
            data: (rows) {
              final totals = <String, int>{};
              for (final row in rows) {
                final currency = '${row['currency']}';
                totals[currency] =
                    (totals[currency] ?? 0) + payrollMinor(row['total']);
              }
              return RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(managementListProvider(path));
                  await ref.read(managementListProvider(path).future);
                },
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(LucideIcons.receipt, color: AppColors.error),
                          const SizedBox(height: AppSpacing.sm),
                          const AppText('Всего внесено расходов'),
                          for (final total in totals.entries)
                            Text(
                              payrollMoney(total.value, total.key),
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          if (totals.isEmpty)
                            const AppText('Расходов за этот месяц пока нет'),
                          const SizedBox(height: AppSpacing.sm),
                          const AppText(
                            'Включая черновики. Валюты считаются отдельно.',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton.icon(
                      key: const Key('admin_add_expense'),
                      onPressed: add,
                      icon: const Icon(LucideIcons.plus),
                      label: const AppText('Добавить расход'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppText(
                      'По категориям',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    for (final category in const {
                      'material': LucideIcons.building2,
                      'transport': LucideIcons.truck,
                      'food': LucideIcons.utensils,
                      'accommodation': LucideIcons.house,
                      'equipment': LucideIcons.wrench,
                      'fuel': LucideIcons.fuel,
                      'salary': LucideIcons.users,
                      'bonus': LucideIcons.gift,
                      'other': LucideIcons.ellipsis,
                    }.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Material(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            leading: Icon(
                              category.value,
                              color: AppColors.primary,
                            ),
                            title: AppText(adminValue(category.key)),
                            subtitle: Text(
                              rows
                                      .where(
                                        (row) =>
                                            row['category'] == category.key,
                                      )
                                      .map(
                                        (row) => payrollMoney(
                                          payrollMinor(row['total']),
                                          '${row['currency']}',
                                        ),
                                      )
                                      .join(' · ')
                                      .isEmpty
                                  ? 'Нет расходов'
                                  : rows
                                        .where(
                                          (row) =>
                                              row['category'] == category.key,
                                        )
                                        .map(
                                          (row) => payrollMoney(
                                            payrollMinor(row['total']),
                                            '${row['currency']}',
                                          ),
                                        )
                                        .join(' · '),
                            ),
                            trailing: const Icon(LucideIcons.chevronRight),
                            onTap: () => records(category.key),
                          ),
                        ),
                      ),
                    TextButton(
                      onPressed: records,
                      child: const AppText('Все расходы за месяц'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
