import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/localized_widgets.dart';
import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/work_duration.dart';

class AttendanceSummary extends StatelessWidget {
  const AttendanceSummary({
    required this.data,
    this.compact = false,
    super.key,
  });
  final Map<String, dynamic> data;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final counts = data['counts'] as Map? ?? {};
    final metrics = [
      ('По расписанию', data['scheduled'] ?? 0, LucideIcons.calendarDays),
      ('Пришли', data['arrived'] ?? 0, LucideIcons.logIn),
      ('На работе', counts['WORKING'] ?? 0, LucideIcons.hardHat),
      ('Ещё не пришли', counts['NOT_ARRIVED'] ?? 0, LucideIcons.clock),
      ('Отсутствуют', counts['ABSENT'] ?? 0, LucideIcons.userRoundX),
      if ((data['on_leave'] as num? ?? 0) > 0)
        ('Отпуск и отдых', data['on_leave'], LucideIcons.calendarDays),
      ('Завершили работу', counts['FINISHED'] ?? 0, LucideIcons.logOut),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(
          'Работников в сводке: ${data['total'] ?? 0}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        if (compact)
          LayoutBuilder(
            builder: (context, constraints) {
              final columns =
                  constraints.maxWidth < 330 ||
                      MediaQuery.textScalerOf(context).scale(16) > 22
                  ? 1
                  : 3;
              final width =
                  (constraints.maxWidth - (columns - 1) * AppSpacing.sm) /
                  columns;
              return Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final metric in [metrics[0], metrics[2], metrics[4]])
                    SizedBox(
                      width: width,
                      child: Material(
                        color: AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                metric.$3,
                                color: metric.$1 == 'Отсутствуют'
                                    ? AppColors.error
                                    : AppColors.primary,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              AppText(
                                '${metric.$2}',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              AppText(
                                metric.$1,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  SizedBox(
                    width: constraints.maxWidth,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: AppText(
                        'Пришли: ${data['arrived'] ?? 0} · Завершили: ${counts['FINISHED'] ?? 0} · Ожидаются: ${counts['NOT_ARRIVED'] ?? 0}',
                      ),
                    ),
                  ),
                ],
              );
            },
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 720
                  ? 3
                  : constraints.maxWidth < 330 ||
                        MediaQuery.textScalerOf(context).scale(16) > 22
                  ? 1
                  : 2;
              final width =
                  (constraints.maxWidth - (columns - 1) * 10) / columns;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final metric in metrics)
                    SizedBox(
                      width: width,
                      child: Card.filled(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 128),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  metric.$3,
                                  size: 22,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(height: 10),
                                AppText(
                                  metric.$1,
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${metric.$2}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall,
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
        const SizedBox(height: 10),
        if (!compact)
          Card.filled(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppText('Общее рабочее время'),
                  const SizedBox(height: 6),
                  AppText(
                    workDuration(
                      data['hours'],
                      minutes: data['worked_minutes'],
                    ),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  const AppText(
                    'Сумма времени всех работников в сводке. Открытые смены учитываются до текущего момента.',
                  ),
                ],
              ),
            ),
          ),
        if ((counts['EXCUSED'] as num? ?? 0) > 0)
          AppText('Уважительная причина: ${counts['EXCUSED']}'),
        if ((counts['UNSCHEDULED'] as num? ?? 0) > 0)
          AppText('Без расписания: ${counts['UNSCHEDULED']}'),
      ],
    );
  }
}
