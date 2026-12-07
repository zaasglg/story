import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/date_time_format.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/work_duration.dart';

class ShiftScanResultCard extends StatelessWidget {
  const ShiftScanResultCard({required this.data, super.key});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final finished = data['state'] == 'FINISHED';
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: finished
                ? colors.primaryContainer
                : colors.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(
                    finished ? LucideIcons.logOut : LucideIcons.logIn,
                    size: 30,
                    color: finished
                        ? colors.onPrimaryContainer
                        : colors.onTertiaryContainer,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: AppText(
                      finished ? 'Уход записан' : 'Приход записан',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: finished
                            ? colors.onPrimaryContainer
                            : colors.onTertiaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${data['full_name'] ?? ''}',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                if (data['employee_id'] != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${data['employee_id']}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: 16),
                _ScanInfo(
                  icon: LucideIcons.building2,
                  label: 'Объект',
                  value: '${data['object_name'] ?? 'Объект не указан'}',
                ),
                if ((data['brigade_name'] ?? data['brigade']) != null)
                  _ScanInfo(
                    icon: LucideIcons.users,
                    label: 'Бригада',
                    value: '${data['brigade_name'] ?? data['brigade']}',
                  ),
                if (data['actor_name'] != null)
                  _ScanInfo(
                    icon: LucideIcons.userRoundCheck,
                    label: 'Отметил мастер',
                    value: '${data['actor_name']}',
                  ),
                const Divider(height: 24),
                _ScanInfo(
                  icon: LucideIcons.logIn,
                  label: 'Приход',
                  value: formatObjectDateTime(data['check_in']),
                ),
                if (finished) ...[
                  _ScanInfo(
                    icon: LucideIcons.logOut,
                    label: 'Уход',
                    value: formatObjectDateTime(data['check_out']),
                  ),
                  const SizedBox(height: 12),
                  const AppText('Рабочее время'),
                  const SizedBox(height: 4),
                  AppText(
                    workDuration(
                      data['hours'],
                      minutes: data['worked_minutes'],
                    ),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  const AppText(
                    'Смена открыта. При уходе покажите обновлённый QR мастеру ещё раз.',
                  ),
                ],
                if (data['recorded_at'] != null) ...[
                  const SizedBox(height: 16),
                  AppText(
                    'Отметка сохранена: ${formatObjectDateTime(data['recorded_at'])}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanInfo extends StatelessWidget {
  const _ScanInfo({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 20,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(label, style: Theme.of(context).textTheme.labelMedium),
              AppText(value, style: Theme.of(context).textTheme.bodyLarge),
            ],
          ),
        ),
      ],
    ),
  );
}
