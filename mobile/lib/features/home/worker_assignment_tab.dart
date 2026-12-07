import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../core/localization/date_time_format.dart';
import '../../core/localization/localized_widgets.dart';
import '../auth/data/auth_repository.dart';
import 'admin_form.dart';
import 'admin_resources.dart';
import 'management_repository.dart';

class WorkerAssignmentTab extends ConsumerStatefulWidget {
  const WorkerAssignmentTab({
    required this.workerId,
    required this.onChanged,
    super.key,
  });

  final String workerId;
  final ValueChanged<Map<String, dynamic>> onChanged;

  @override
  ConsumerState<WorkerAssignmentTab> createState() =>
      _WorkerAssignmentTabState();
}

class _WorkerAssignmentTabState extends ConsumerState<WorkerAssignmentTab> {
  bool busy = false;
  String get path => '/admin/catalog/workers/${widget.workerId}';
  String get endpoint => '/admin/workers/${widget.workerId}/assignment';

  Future<void> refreshWorker() async {
    ref.invalidate(managementListProvider('/admin/workers'));
    ref.invalidate(managementRecordProvider(path));
    final response = await ref.read(managementRecordProvider(path).future);
    final worker = Map<String, dynamic>.from(response['item'] as Map);
    if (mounted) widget.onChanged(worker);
  }

  Future<void> edit(Map<String, dynamic>? assignment) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminForm(
          title: assignment == null
              ? 'Назначить сотрудника'
              : 'Изменить назначение',
          fields: adminResources['/admin/assignments']!.fields.skip(1).toList(),
          endpoint: endpoint,
          method: 'POST',
          initial: assignment ?? {},
          description: 'Выберите бригаду и объект. Мастер определяется по бригаде. Предыдущее назначение сохранится в истории.',
        ),
      ),
    );
    if (saved == true && mounted) await refreshWorker();
  }

  Future<void> end() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Завершить назначение?'),
        content: const AppText(
          'Сотрудник будет снят с бригады и объекта. История назначения сохранится.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const AppText('Завершить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => busy = true);
    try {
      await ref.read(apiClientProvider).dio.delete<void>(endpoint);
      await refreshWorker();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText(
              'Не удалось завершить назначение. Повторите попытку.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final record = ref.watch(managementRecordProvider(path));
    final masters = ref.watch(managementListProvider('/admin/masters'));
    return record.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Column(
        children: [
          const AppText('Не удалось загрузить назначение'),
          TextButton(
            onPressed: () => ref.invalidate(managementRecordProvider(path)),
            child: const AppText('Повторить'),
          ),
        ],
      ),
      data: (response) {
        final worker = Map<String, dynamic>.from(response['item'] as Map);
        final assignment = (worker['assignment'] as Map?)
            ?.cast<String, dynamic>();
        String? masterName;
        for (final master in masters.value ?? <Map<String, dynamic>>[]) {
          if (master['id'] == assignment?['master_user_id']) {
            masterName = '${master['full_name']}';
          }
        }
        return Material(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText(
                  'Текущее назначение',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                if (assignment == null)
                  const AppText(
                    'Сотрудник пока не назначен в бригаду. Выберите бригаду и объект, чтобы определить место работы.',
                  )
                else ...[
                  _AssignmentValue(label: 'Город', value: worker['city']),
                  _AssignmentValue(
                    label: 'Бригада',
                    value: assignment['brigade_name'],
                  ),
                  _AssignmentValue(
                    label: 'Объект',
                    value: assignment['object_name'],
                  ),
                  _AssignmentValue(
                    label: 'Ответственный мастер',
                    value:
                        masterName ??
                        (masters.isLoading
                            ? 'Загрузка…'
                            : 'Не удалось загрузить имя'),
                  ),
                  _AssignmentValue(
                    label: 'Дата назначения',
                    value: formatDateTimeValue(assignment['effective_from']),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  key: const Key('worker_assignment_edit'),
                  onPressed: busy ? null : () => edit(assignment),
                  child: AppText(
                    assignment == null
                        ? 'Назначить сотрудника'
                        : 'Изменить назначение',
                  ),
                ),
                if (assignment != null)
                  TextButton(
                    key: const Key('worker_assignment_end'),
                    onPressed: busy ? null : end,
                    child: const AppText('Завершить назначение'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AssignmentValue extends StatelessWidget {
  const _AssignmentValue({required this.label, required this.value});
  final String label;
  final Object? value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.xs),
        AppText(
          value == null || '$value'.isEmpty ? 'Не указано' : '$value',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ],
    ),
  );
}
