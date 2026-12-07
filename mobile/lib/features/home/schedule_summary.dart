import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import 'admin_resources.dart';

String scheduleStatus(Map<String, dynamic> item) =>
    item['is_working_day'] == false
    ? 'Выходной'
    : item['approved'] == false
    ? 'Не утверждено'
    : 'Запланировано';

class ScheduleSummary extends StatelessWidget {
  const ScheduleSummary({required this.item, required this.names, super.key});
  final Map<String, dynamic> item;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final lines = [
      (LucideIcons.calendarDays, 'Дата смены', adminValue(item['work_date'])),
      (
        LucideIcons.clock,
        'Время',
        '${_time(item['shift_start'])} — ${_time(item['shift_end'])}',
      ),
      (
        LucideIcons.building2,
        'Объект',
        '${item['object_name'] ?? names['${item['object_id']}'] ?? tr(context, 'Не указан')}',
      ),
      (
        LucideIcons.users,
        'Бригада',
        '${item['brigade_name'] ?? names['${item['brigade_id']}'] ?? tr(context, 'Не указана')}',
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    line.$1,
                    size: AppSpacing.md,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      '${tr(context, line.$2)}: ${line.$3}',
                      style: text.bodySmall?.copyWith(color: colors.onSurface),
                    ),
                  ),
                ],
              ),
            ),
          if (item['shift_start'] != null &&
              item['shift_end'] != null &&
              '${item['shift_end']}'.compareTo('${item['shift_start']}') <= 0)
            AppText(
              'Окончание на следующий день',
              style: text.labelSmall?.copyWith(color: colors.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

String _time(Object? value) {
  final raw = '${value ?? ''}';
  return raw.length >= 5 ? raw.substring(0, 5) : '—';
}
