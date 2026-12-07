import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import 'attendance_screen.dart';

class AttendanceDayDetails extends StatelessWidget {
  const AttendanceDayDetails({
    required this.row,
    required this.onManageAbsence,
    super.key,
  });

  final Map<String, dynamic> row;
  final VoidCallback onManageAbsence;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final arrived = row['check_in'] != null;
    final state = '${row['state']}';
    final color = arrived
        ? AppColors.success
        : state == 'ABSENT'
        ? colors.error
        : colors.primary;
    final date = DateTime.tryParse('${row['work_date']}');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(
                LucideIcons.calendarDays,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  date == null
                      ? attendanceTime(row['work_date'])
                      : MaterialLocalizations.of(context).formatFullDate(date),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppText(
                  'Посещаемость',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: AppSpacing.md),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          arrived
                              ? LucideIcons.circleCheck
                              : LucideIcons.calendarDays,
                          size: 18,
                          color: color,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: AppText(
                            attendanceState(state),
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      LucideIcons.building2,
                      size: 20,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(
                            'Объект',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          AppText(
                            '${row['object_name'] ?? 'Объект не назначен'}',
                            style: theme.textTheme.bodyMedium,
                          ),
                          if (row['brigade_name'] != null)
                            Text(
                              '${row['brigade_name']}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Divider(height: 1),
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stacked =
                        MediaQuery.textScalerOf(context).scale(14) > 20;
                    return Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.md,
                      children: [
                        for (final metric in [
                          ('Приход', _clockTime(row['check_in'])),
                          ('Уход', _clockTime(row['check_out'])),
                          ('Отработано', attendanceDuration(row['hours'])),
                        ])
                          SizedBox(
                            width: stacked
                                ? constraints.maxWidth
                                : (constraints.maxWidth - AppSpacing.sm * 2) /
                                      3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AppText(
                                  metric.$1,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  metric.$2,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Material(
            color: colors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppRadius.md),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              key: const Key('attendance_manage_absence'),
              contentPadding: const EdgeInsets.all(AppSpacing.md),
              leading: Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(LucideIcons.calendarDays, color: colors.primary),
              ),
              title: const AppText('Отпуск и отдых'),
              subtitle: const AppText('Назначить или изменить период'),
              trailing: Icon(
                LucideIcons.chevronRight,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
              onTap: onManageAbsence,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}

String _clockTime(Object? value) =>
    RegExp(r'T(\d{2}:\d{2})').firstMatch('$value')?.group(1) ?? '—';
