import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/date_time_format.dart';
import '../../core/localization/localized_widgets.dart';

class ObjectCalendarSummary extends StatelessWidget {
  const ObjectCalendarSummary({required this.record, super.key});
  final Map<String, dynamic> record;

  @override
  Widget build(BuildContext context) {
    final working = record['is_working_day'] == true;
    final color = working
        ? AppColors.success
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.calendarDays, size: AppSpacing.md, color: color),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  formatDateTimeValue(record['work_date'], dateOnly: true),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: color.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: AppText(
              working ? 'Объект работает' : 'Выходной · объект закрыт',
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: color),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${record['reason'] ?? ''}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
