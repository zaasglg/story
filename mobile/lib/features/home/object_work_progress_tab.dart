import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/date_time_format.dart';
import '../../core/localization/work_duration.dart';
import '../../core/widgets/employee_photo.dart';
import '../auth/data/auth_repository.dart';
import 'management_repository.dart';
import 'admin_form.dart';
import 'admin_resources.dart';

class ObjectWorkProgressTab extends ConsumerStatefulWidget {
  const ObjectWorkProgressTab({
    required this.objectId,
    required this.canComplete,
    required this.onChanged,
    super.key,
  });
  final String objectId;
  final bool canComplete;
  final VoidCallback onChanged;
  @override
  ConsumerState<ObjectWorkProgressTab> createState() =>
      _ObjectWorkProgressTabState();
}

class _ObjectWorkProgressTabState extends ConsumerState<ObjectWorkProgressTab> {
  int _offset = 0;
  bool _saving = false;
  @override
  Widget build(BuildContext context) {
    final path =
        '/objects/${widget.objectId}/work-progress?limit=25&offset=$_offset';
    final provider = managementRecordProvider(path);
    final report = ref.watch(provider);
    return report.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: TextButton(
          onPressed: () => ref.invalidate(provider),
          child: const AppText('Не удалось загрузить ход работ. Повторить'),
        ),
      ),
      data: (data) {
        final items = (data['items'] as List).cast<Map<String, dynamic>>();
        final complete = data['status'] == 'COMPLETED';
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(provider);
            await ref.read(provider.future);
          },
          child: ListView.builder(
            padding: const EdgeInsets.all(AppSpacing.md),
            itemCount: items.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Material(
                      color: AppColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText(
                              complete ? 'Объект завершён' : 'Ход работ',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AppText(
                              'Выполнено: ${data['m3']} м³',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AppText(
                              'Отработано: ${workDuration(data['hours'])}',
                            ),
                            const SizedBox(height: AppSpacing.md),
                            if (data['planned_volume_m3'] != null)
                              _RemainingWork(
                                label: 'Объём',
                                plan: '${data['planned_volume_m3']}',
                                done: '${data['m3']}',
                                remaining: '${data['remaining_m3']}',
                                unit: 'м³',
                              ),
                            if (data['planned_hours'] != null)
                              _RemainingWork(
                                label: 'Часы',
                                plan: '${data['planned_hours']}',
                                done: '${data['hours']}',
                                remaining: '${data['remaining_hours']}',
                                unit: 'ч',
                              ),
                            if (data['planned_volume_m3'] == null &&
                                data['planned_hours'] == null)
                              const AppText(
                                'План не задан. Укажите план, чтобы увидеть, сколько осталось.',
                              ),
                            if (widget.canComplete)
                              TextButton.icon(
                                icon: const Icon(LucideIcons.pencil),
                                label: const AppText('Изменить план'),
                                onPressed: () async {
                                  final saved = await Navigator.of(context)
                                      .push<bool>(
                                        MaterialPageRoute(
                                          builder: (_) => AdminForm(
                                            title: 'План работ',
                                            fields: const [
                                              AdminField(
                                                'progress_unit',
                                                'Единицы плана',
                                                choices: ['hours', 'm3'],
                                              ),
                                              AdminField(
                                                'planned_volume_m3',
                                                'План, м³',
                                                kind: AdminFieldKind.number,
                                                required: false,
                                                min: .01,
                                                max: 999999999999.99,
                                              ),
                                              AdminField(
                                                'planned_hours',
                                                'План, часов',
                                                kind: AdminFieldKind.number,
                                                required: false,
                                                min: .01,
                                                max: 999999999999.99,
                                              ),
                                            ],
                                            endpoint:
                                                '/boss/objects/${widget.objectId}',
                                            method: 'PATCH',
                                            initial: data,
                                          ),
                                        ),
                                      );
                                  if (saved == true && mounted) {
                                    ref.invalidate(provider);
                                    widget.onChanged();
                                  }
                                },
                              ),
                            const SizedBox(height: AppSpacing.sm),
                            const AppText(
                              'Итоги включают только подтверждённые рабочие дни.',
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.canComplete && !complete) ...[
                      const SizedBox(height: AppSpacing.md),
                      OutlinedButton.icon(
                        onPressed: _saving
                            ? null
                            : () async {
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (dialogContext) => AlertDialog(
                                    title: const AppText('Завершить объект?'),
                                    content: const AppText(
                                      'Статус изменится на «Завершён». История работ сохранится.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogContext, false),
                                        child: const AppText('Отмена'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogContext, true),
                                        child: const AppText('Завершить'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed != true || !mounted) return;
                                setState(() => _saving = true);
                                try {
                                  await ref
                                      .read(apiClientProvider)
                                      .dio
                                      .patch(
                                        '/boss/objects/${widget.objectId}',
                                        data: {'status': 'COMPLETED'},
                                      );
                                  if (!mounted) return;
                                  ref.invalidate(provider);
                                  widget.onChanged();
                                } catch (_) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: AppText(
                                          'Не удалось завершить объект.',
                                        ),
                                      ),
                                    );
                                  }
                                } finally {
                                  if (mounted) setState(() => _saving = false);
                                }
                              },
                        icon: const Icon(LucideIcons.circleCheck),
                        label: const AppText('Завершить объект'),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    AppText(
                      'Работа сотрудников по дням',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (items.isEmpty)
                      const AppText(
                        'Рабочих дней пока нет. Администратор вносит часы или объём в карточке сотрудника.',
                      ),
                  ],
                );
              }
              if (index > items.length) {
                return Wrap(
                  spacing: AppSpacing.md,
                  children: [
                    if (_offset > 0)
                      TextButton(
                        onPressed: () => setState(() => _offset -= 25),
                        child: const AppText('Предыдущие'),
                      ),
                    if ((data['total'] as num) > _offset + items.length)
                      TextButton(
                        onPressed: () => setState(() => _offset += 25),
                        child: const AppText('Следующие'),
                      ),
                  ],
                );
              }
              final item = items[index - 1];
              final name = '${item['worker_name']}';
              final initials = name
                  .split(RegExp(r'\s+'))
                  .where((part) => part.isNotEmpty)
                  .take(2)
                  .map((part) => part.characters.first)
                  .join();
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Material(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(AppSpacing.md),
                    leading: SizedBox.square(
                      dimension: AppSizes.employeeAvatar,
                      child: ClipOval(
                        child: EmployeePhoto(
                          url: item['photo_url'] as String?,
                          fallback: CircleAvatar(child: Text(initials)),
                        ),
                      ),
                    ),
                    title: AppText(name),
                    subtitle: AppText(
                      '${formatTemporalValue(item['work_date'])}\n${item['brigade_name']}\n${workDuration(item['hours'])} · ${item['m3']} м³\n${switch (item['status']) {
                        'APPROVED' => 'Подтверждено',
                        'REJECTED' => 'Отклонено',
                        _ => 'Черновик',
                      }}',
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _RemainingWork extends StatelessWidget {
  const _RemainingWork({
    required this.label,
    required this.plan,
    required this.done,
    required this.remaining,
    required this.unit,
  });
  final String label;
  final String plan;
  final String done;
  final String remaining;
  final String unit;
  @override
  Widget build(BuildContext context) {
    final target = double.tryParse(plan) ?? 0;
    final actual = double.tryParse(done) ?? 0;
    final ratio = target > 0 ? (actual / target).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppText(
            '$label · План: $plan $unit',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppText(
            'Осталось: $remaining $unit',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.sm),
          LinearProgressIndicator(
            value: ratio,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          const SizedBox(height: AppSpacing.xs),
          AppText(
            actual > target
                ? 'План перевыполнен'
                : 'Выполнено ${(ratio * 100).toStringAsFixed(0)}%',
          ),
        ],
      ),
    );
  }
}
