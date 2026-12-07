import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../core/localization/date_time_format.dart';
import '../../core/localization/localized_widgets.dart';
import 'admin_form.dart';
import 'admin_resources.dart';
import 'management_repository.dart';

class WorkerWorkDaysTab extends ConsumerStatefulWidget {
  const WorkerWorkDaysTab({required this.worker, super.key});
  final Map<String, dynamic> worker;

  @override
  ConsumerState<WorkerWorkDaysTab> createState() => _WorkerWorkDaysTabState();
}

class _WorkerWorkDaysTabState extends ConsumerState<WorkerWorkDaysTab> {
  int visible = 10;

  Future<void> edit([Map<String, dynamic>? day]) async {
    final resource = adminResources['/admin/work-days']!;
    final assignment = widget.worker['assignment'] as Map? ?? {};
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminForm(
          title: day == null
              ? 'Добавить рабочий день'
              : 'Изменить рабочий день',
          endpoint: day == null
              ? resource.path
              : '${resource.path}/${day['id']}',
          method: day == null ? 'POST' : 'PATCH',
          fields: day == null
              ? resource.fields.skip(1).toList()
              : resource.editFields!,
          fixedValues: day == null
              ? {'worker_user_id': widget.worker['id']}
              : const {},
          initial:
              day ??
              {
                'brigade_id': assignment['brigade_id'],
                'object_id': assignment['object_id'],
              },
          description: 'Достаточно указать часы или объём. Запись относится только к этому сотруднику.',
        ),
      ),
    );
    if (saved == true && mounted) {
      ref.invalidate(managementListProvider('/admin/work-days'));
      ref.invalidate(managementPageProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = managementListProvider('/admin/work-days');
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(
              'Часы и объём',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              key: const Key('worker_add_work_day'),
              onPressed: edit,
              child: const AppText('Добавить рабочий день'),
            ),
            const SizedBox(height: AppSpacing.md),
            ref
                .watch(provider)
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Column(
                    children: [
                      const AppText('Не удалось загрузить рабочие дни'),
                      TextButton(
                        onPressed: () => ref.invalidate(provider),
                        child: const AppText('Повторить'),
                      ),
                    ],
                  ),
                  data: (rows) {
                    final days =
                        rows
                            .where(
                              (row) =>
                                  '${row['worker_user_id']}' ==
                                  '${widget.worker['id']}',
                            )
                            .toList()
                          ..sort(
                            (a, b) => '${b['work_date']}'.compareTo(
                              '${a['work_date']}',
                            ),
                          );
                    if (days.isEmpty) {
                      return const AppText('Рабочие дни пока не добавлены');
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final day in days.take(visible))
                          ListTile(
                            key: ValueKey('worker_work_day_${day['id']}'),
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              formatDateTimeValue(
                                day['work_date'],
                                dateOnly: true,
                              ),
                            ),
                            subtitle: Text(
                              '${day['hours']} ч · ${day['m3']} м³\n${day['object_name'] ?? 'Объект не указан'} · ${adminValue(day['status'])}',
                            ),
                            isThreeLine: true,
                            trailing: const Icon(Icons.edit_outlined),
                            onTap: () => edit(day),
                          ),
                        if (days.length > visible)
                          TextButton(
                            onPressed: () => setState(() => visible += 10),
                            child: const AppText('Показать ещё'),
                          ),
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
