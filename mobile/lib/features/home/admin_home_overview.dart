import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import 'audit_screen.dart';
import 'management_repository.dart';
import 'operational_dashboard.dart';
import 'admin_resources.dart';
import '../../core/localization/translations.dart';

class AdminHomeOverview extends ConsumerWidget {
  const AdminHomeOverview({required this.onOpen, super.key});
  final ValueChanged<String> onOpen;
  static const reportPath = '/admin/dashboard?days=30';
  static const auditPath = '/admin/audit?limit=5&hide_session_refresh=true';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(managementRecordProvider(reportPath));
    final brigades = ref.watch(managementListProvider('/admin/brigades'));
    final audit = ref.watch(managementListProvider(auditPath));
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    Future<void> refresh() async {
      ref.invalidate(managementRecordProvider(reportPath));
      ref.invalidate(managementListProvider('/admin/brigades'));
      ref.invalidate(managementListProvider(auditPath));
      try {
        await ref.read(managementRecordProvider(reportPath).future);
      } catch (_) {}
    }

    final today = Map<String, dynamic>.from(
      report.asData?.value['today'] as Map? ?? {},
    );
    final metrics = [
      (
        'Сотрудники',
        report.asData?.value['active_workers'],
        LucideIcons.users,
        '/admin/workers',
        false,
      ),
      (
        'Бригады',
        brigades.asData?.value.length,
        LucideIcons.usersRound,
        '/admin/brigades',
        true,
      ),
      (
        'Объекты',
        report.asData?.value['active_objects'],
        LucideIcons.building2,
        '/admin/objects',
        false,
      ),
      (
        'На смене',
        today['working'],
        LucideIcons.hardHat,
        '/admin/attendance',
        true,
      ),
      (
        'Уважительная причина',
        today['excused'],
        LucideIcons.calendarCheck,
        '/admin/attendance',
        false,
      ),
      (
        'Отсутствуют',
        today['absent'],
        LucideIcons.userRoundX,
        '/admin/attendance',
        false,
      ),
    ];
    final date =
        DateTime.tryParse('${report.asData?.value['date_to']}') ??
        DateTime.now();
    return ColoredBox(
      color: AppColors.executiveHeader,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
        child: Material(
          color: colors.surfaceContainerLowest,
          child: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Row(
                  children: [
                    Icon(
                      LucideIcons.calendarDays,
                      size: AppSpacing.md,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        MaterialLocalizations.of(context).formatFullDate(date),
                        style: text.bodyMedium,
                      ),
                    ),
                    IconButton(
                      onPressed: report.isLoading ? null : refresh,
                      icon: const Icon(LucideIcons.refreshCw),
                      tooltip: 'Обновить',
                    ),
                  ],
                ),
                if (report.isLoading) const LinearProgressIndicator(),
                if (report.hasError) ...[
                  const AppText('Не удалось загрузить сводку'),
                  TextButton(
                    onPressed: refresh,
                    child: const AppText('Повторить'),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns =
                        constraints.maxWidth < 300 ||
                            MediaQuery.textScalerOf(context).scale(14) > 20
                        ? 1
                        : 2;
                    return Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final metric in metrics)
                          SizedBox(
                            width:
                                (constraints.maxWidth -
                                    AppSpacing.sm * (columns - 1)) /
                                columns,
                            child: Material(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              child: InkWell(
                                onTap: () => onOpen(metric.$4),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(
                                          AppSpacing.sm,
                                        ),
                                        decoration: BoxDecoration(
                                          color: metric.$1 == 'Отсутствуют'
                                              ? colors.errorContainer
                                              : metric.$5
                                              ? AppColors.successContainer
                                              : colors.primaryContainer,
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.sm,
                                          ),
                                        ),
                                        child: Icon(
                                          metric.$3,
                                          size: AppSpacing.lg,
                                          color: metric.$1 == 'Отсутствуют'
                                              ? colors.error
                                              : metric.$5
                                              ? AppColors.success
                                              : colors.primary,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            AppText(
                                              metric.$1,
                                              style: text.labelSmall?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                            ),
                                            const SizedBox(
                                              height: AppSpacing.sm,
                                            ),
                                            Text(
                                              '${metric.$2 ?? '—'}',
                                              style: text.headlineSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: AppText(
                        'Последние действия',
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => onOpen('/admin/audit'),
                      child: const AppText('Все'),
                    ),
                  ],
                ),
                Material(
                  color: colors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: audit.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(AppSpacing.md),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (_, _) => TextButton(
                      onPressed: () =>
                          ref.invalidate(managementListProvider(auditPath)),
                      child: const AppText('Повторить'),
                    ),
                    data: (rows) => rows.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(AppSpacing.lg),
                            child: AppText('Записей пока нет'),
                          )
                        : Column(
                            children: [
                              for (final row in rows)
                                ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: AppSpacing.sm,
                                  ),
                                  leading: Icon(
                                    row['succeeded'] == false
                                        ? LucideIcons.circleX
                                        : LucideIcons.circleCheck,
                                    color: row['succeeded'] == false
                                        ? colors.error
                                        : AppColors.success,
                                  ),
                                  title: AppText(
                                    auditActionLabel('${row['action']}'),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: AppSpacing.xs),
                                      Text(
                                        '${tr(context, 'Кто')}: ${row['actor_name'] ?? tr(context, 'Администратор')}',
                                      ),
                                      if (row['subject_name'] != null)
                                        Text(
                                          '${tr(context, 'Кого / что')}: ${row['subject_name']}',
                                          style: text.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      for (final change
                                          in (row['changes'] as List? ?? [])
                                              .take(3))
                                        Text(
                                          _changeText(
                                            Map<String, dynamic>.from(
                                              change as Map,
                                            ),
                                            context,
                                          ),
                                        ),
                                      if (row['succeeded'] == false)
                                        AppText(
                                          'Действие не выполнено',
                                          style: TextStyle(color: colors.error),
                                        ),
                                      const SizedBox(height: AppSpacing.xs),
                                      Text(
                                        _eventTime(row['created_at'], context),
                                        style: text.labelSmall?.copyWith(
                                          color: colors.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                  onTap: () => onOpen('/admin/audit'),
                                ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: const AppText('Подробный отчёт')),
                        body: OperationalDashboard(
                          onOpen: (path) {
                            Navigator.pop(context);
                            onOpen(path);
                          },
                        ),
                      ),
                    ),
                  ),
                  icon: const Icon(LucideIcons.chartNoAxesCombined),
                  label: const AppText('Подробный отчёт'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _eventTime(Object? value, BuildContext context) {
  final date = DateTime.tryParse('$value')?.toLocal();
  if (date == null) return '—';
  return '${MaterialLocalizations.of(context).formatShortDate(date)} · '
      '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
}

String _changeText(Map<String, dynamic> change, BuildContext context) {
  final label =
      const {
        'full_name': 'Имя',
        'name': 'Название',
        'status': 'Статус',
        'position': 'Должность',
        'city': 'Город',
        'address': 'Адрес',
        'quantity': 'Количество',
        'hours': 'Часы',
        'm3': 'Объём',
      }[change['field']] ??
      'Изменение';
  final after = tr(context, adminValue(change['after']));
  final before = change['before'];
  return '${tr(context, label)}: ${before == null ? after : '${tr(context, adminValue(before))} → $after'}';
}
