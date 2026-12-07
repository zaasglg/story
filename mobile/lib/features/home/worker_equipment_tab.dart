import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/employee_photo.dart';
import 'management_repository.dart';
import 'admin_form.dart';
import 'admin_resources.dart';

class WorkerEquipmentTab extends ConsumerWidget {
  const WorkerEquipmentTab({
    required this.workerId,
    this.canManage = false,
    super.key,
  });
  final String workerId;
  final bool canManage;

  Future<void> form(
    BuildContext context,
    WidgetRef ref, {
    Map<String, dynamic>? issue,
  }) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminForm(
          title: issue == null ? 'Выдать инвентарь' : 'Возврат инвентаря',
          fields: issue == null
              ? adminResources['/admin/equipment/issues']!.fields
                    .skip(1)
                    .toList()
              : const [
                  AdminField(
                    'return_date',
                    'Дата возврата',
                    kind: AdminFieldKind.date,
                  ),
                ],
          endpoint: issue == null
              ? '/admin/equipment/issues'
              : '/admin/equipment/issues/${issue['id']}/return',
          method: 'POST',
          fixedValues: issue == null ? {'worker_user_id': workerId} : const {},
          initial: const {},
        ),
      ),
    );
    if (saved == true) {
      ref.invalidate(managementListProvider('/admin/equipment/issues'));
      ref.invalidate(managementListProvider('/admin/equipment'));
      ref.invalidate(managementPageProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = managementListProvider(
      canManage ? '/admin/equipment/issues' : '/boss/equipment/issues',
    );
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(
              'Выданный инвентарь',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            if (canManage) ...[
              FilledButton.icon(
                key: const Key('worker_issue_equipment'),
                onPressed: () => form(context, ref),
                icon: const Icon(LucideIcons.plus),
                label: const AppText('Выдать инвентарь'),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            ref
                .watch(provider)
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Column(
                    children: [
                      const AppText('Не удалось загрузить оборудование'),
                      TextButton.icon(
                        onPressed: () => ref.invalidate(provider),
                        icon: const Icon(LucideIcons.refreshCw),
                        label: const AppText('Қайта жүктеу'),
                      ),
                    ],
                  ),
                  data: (rows) {
                    final items = rows
                        .where(
                          (item) => '${item['worker_user_id']}' == workerId,
                        )
                        .toList();
                    if (items.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                        child: Column(
                          children: [
                            Icon(LucideIcons.hardHat),
                            SizedBox(height: AppSpacing.sm),
                            AppText('Берілген жабдық жоқ'),
                          ],
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'На руках: ${items.where((item) => item['return_date'] == null).fold<int>(0, (total, item) => total + (item['quantity'] as num).toInt())} шт.',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Возвращено: ${items.where((item) => item['return_date'] != null).fold<int>(0, (total, item) => total + (item['quantity'] as num).toInt())} шт.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Всего выдач: ${items.length}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        for (final item in items) ...[
                          _EquipmentIssue(item: item),
                          if (canManage && item['return_date'] == null)
                            TextButton.icon(
                              onPressed: () => form(context, ref, issue: item),
                              icon: const Icon(LucideIcons.packageCheck),
                              label: const AppText('Оформить возврат'),
                            ),
                        ],
                      ],
                    );
                  },
                ),
          ],
        ),
      ),
    );
  }
}

class _EquipmentIssue extends StatelessWidget {
  const _EquipmentIssue({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final returned = item['return_date'] != null;
    final issued = DateTime.tryParse('${item['issue_date']}');
    final date = issued == null
        ? '—'
        : MaterialLocalizations.of(context).formatShortDate(issued);
    final returnDate = DateTime.tryParse('${item['return_date']}');
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: SizedBox.square(
              dimension: AppSizes.equipmentThumbnail,
              child: EmployeePhoto(
                url: item['equipment_photo_url'] as String?,
                fallback: ColoredBox(
                  color: colors.surface,
                  child: Icon(
                    LucideIcons.hardHat,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${item['equipment_name']}', style: text.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Количество: ${item['quantity']} шт.',
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Дата выдачи: $date',
                  style: text.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (returned) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Дата возврата: ${returnDate == null ? '—' : MaterialLocalizations.of(context).formatShortDate(returnDate)}',
                    style: text.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: returned
                        ? colors.surfaceContainerHigh
                        : AppColors.successContainer,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: AppText(
                    returned ? 'Қайтарылды' : 'Берілді',
                    style: text.labelSmall?.copyWith(
                      color: returned
                          ? colors.onSurfaceVariant
                          : AppColors.success,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
