import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/date_time_format.dart';
import '../../core/localization/work_duration.dart';
import '../../core/widgets/employee_photo.dart';

class AttendanceEmployeeContent extends StatelessWidget {
  const AttendanceEmployeeContent({
    required this.row,
    required this.status,
    super.key,
  });

  final Map<String, dynamic> row;
  final String status;

  @override
  Widget build(BuildContext context) {
    final name = '${row['worker_name'] ?? 'Сотрудник'}';
    final initials = name
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first)
        .join();
    final active = row['state'] == 'WORKING' || row['state'] == 'FINISHED';
    final color = active
        ? AppColors.success
        : row['state'] == 'ABSENT'
        ? AppColors.error
        : AppColors.onSurfaceVariant;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: AppSizes.employeeAvatar,
                height: AppSizes.employeeAvatar,
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withValues(alpha: .09),
                ),
                child: EmployeePhoto(
                  url: row['photo_url'] as String?,
                  fallback: Text(
                    initials,
                    style: text.titleLarge?.copyWith(color: AppColors.primary),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      name,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    AppText(
                      '${row['brigade_name'] ?? 'Бригада не указана'}',
                      style: text.bodySmall?.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .09),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: AppText(
                  status,
                  style: text.labelMedium?.copyWith(color: color),
                ),
              ),
              AppText(
                workDuration(row['hours'], minutes: row['worked_minutes']),
                style: text.labelMedium,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                LucideIcons.building2,
                size: AppSpacing.md,
                color: AppColors.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppText(
                  '${row['object_name'] ?? 'Объект не указан'}',
                  style: text.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: [
              AppText(
                'Приход: ${formatObjectDateTime(row['check_in'])}',
                style: text.bodySmall,
              ),
              AppText(
                'Уход: ${formatObjectDateTime(row['check_out'])}',
                style: text.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
