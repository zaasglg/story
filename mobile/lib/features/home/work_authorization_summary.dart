import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/date_time_format.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/employee_photo.dart';

class AuthorizationEmployeeTitle extends StatelessWidget {
  const AuthorizationEmployeeTitle({
    required this.name,
    this.photoUrl,
    this.role,
    super.key,
  });
  final String name;
  final String? photoUrl;
  final String? role;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ClipOval(
        child: SizedBox.square(
          dimension: AppSizes.employeeAvatar,
          child: EmployeePhoto(
            url: photoUrl,
            fallback: ColoredBox(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Center(
                child: Text(
                  name.trim().isEmpty
                      ? '?'
                      : name.trim().characters.first.toUpperCase(),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: Theme.of(context).textTheme.titleMedium),
            if (role != null)
              AppText(
                role == 'MASTER' ? 'Мастер' : 'Работник',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    ],
  );
}

String authorizationStatus(Map<String, dynamic> record, {DateTime? now}) {
  if (record['revoked_at'] != null) return 'Отозвано';
  final clock = now ?? DateTime.now();
  final today = DateTime(clock.year, clock.month, clock.day);
  final start = DateTime.tryParse('${record['valid_from']}');
  final end = DateTime.tryParse('${record['valid_until']}');
  if (start == null || end == null) return 'Проверьте срок';
  if (today.isBefore(start)) return 'Ещё не началось';
  if (today.isAfter(end)) return 'Истекло';
  return 'Действует';
}

class WorkAuthorizationSummary extends StatelessWidget {
  const WorkAuthorizationSummary({required this.record, super.key});
  final Map<String, dynamic> record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = authorizationStatus(record);
    final color = switch (status) {
      'Действует' => AppColors.success,
      'Истекло' || 'Отозвано' => AppColors.error,
      _ => theme.colorScheme.onSurfaceVariant,
    };
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                  color: color.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      status == 'Действует'
                          ? LucideIcons.shieldCheck
                          : LucideIcons.shieldAlert,
                      color: color,
                      size: AppSpacing.md,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    AppText(
                      status,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
              const AppText('Разрешение на работу'),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: [
              _AuthorizationDate(
                label: 'Действует с',
                value: record['valid_from'],
              ),
              _AuthorizationDate(
                label: 'Действует до',
                value: record['valid_until'],
              ),
            ],
          ),
          if (record['revoked_at'] != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Отозвано: ${formatDateTimeValue(record['revoked_at'])}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _AuthorizationDate extends StatelessWidget {
  const _AuthorizationDate({required this.label, required this.value});
  final String label;
  final Object? value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppText(
        label,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        formatDateTimeValue(value, dateOnly: true),
        style: Theme.of(context).textTheme.titleSmall,
      ),
    ],
  );
}
