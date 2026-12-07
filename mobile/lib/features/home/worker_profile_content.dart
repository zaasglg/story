import '../../core/localization/employee_identity.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../operations/documents_screen.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/employee_photo.dart';
import '../workforce/domain/worker_summary.dart';
import 'worker_salary_account.dart';

class WorkerProfileContent extends StatelessWidget {
  const WorkerProfileContent({
    required this.profile,
    this.cityLabel,
    super.key,
  });
  final WorkerSummary profile;
  final String? cityLabel;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.md,
      AppSpacing.md,
      AppSizes.navigationHeight + AppSpacing.xl,
    ),
    children: [
      _ProfileIdentity(profile: profile),
      const SizedBox(height: AppSpacing.lg),
      _ProfileSection(
        title: 'Личные данные',
        children: [
          _ProfileField(
            icon: LucideIcons.phone,
            label: 'Телефон',
            value: profile.phone,
          ),
          _ProfileField(
            icon: LucideIcons.badgeCheck,
            label: 'Табельный номер',
            value: profile.employeeId,
          ),
          if (profile.passportNumber?.isNotEmpty == true)
            _ProfileField(
              icon: LucideIcons.idCard,
              label: 'Паспорт',
              value: profile.passportNumber,
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      if (profile.identityDetails.entries.any(
        (entry) => entry.key != 'passport_number' && entry.value != null,
      )) ...[
        _ProfileSection(
          title: 'Паспортные данные',
          children: [
            for (final entry in employeeIdentityLabels.entries)
              if (entry.key != 'passport_number' &&
                  profile.identityDetails[entry.key] != null)
                _ProfileField(
                  icon: LucideIcons.idCard,
                  label: entry.value,
                  value: employeeIdentityValue(
                    entry.key,
                    profile.identityDetails[entry.key],
                  ),
                ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
      _ProfileSection(
        title: 'Место работы',
        children: [
          _ProfileField(
            icon: LucideIcons.mapPin,
            label: 'Город',
            value: cityLabel ?? profile.city,
          ),
          _ProfileField(
            icon: LucideIcons.users,
            label: 'Бригада',
            value: profile.brigadeName,
          ),
          _ProfileField(
            icon: LucideIcons.building2,
            label: 'Объект',
            value: profile.objectName,
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      Material(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(LucideIcons.files, color: AppColors.primary),
          title: const AppText('Мои документы'),
          subtitle: const AppText('Паспорт, медкнижка и другие файлы'),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => Navigator.push<void>(
            context,
            MaterialPageRoute(builder: (_) => const DocumentsPage()),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      const WorkerSalaryAccount.own(),
      const SizedBox(height: AppSpacing.lg),
    ],
  );
}

class _ProfileIdentity extends StatelessWidget {
  const _ProfileIdentity({required this.profile});
  final WorkerSummary profile;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final initials = profile.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((name) => name.isNotEmpty)
        .take(2)
        .map((name) => name.characters.first)
        .join();
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          SizedBox.square(
            dimension: AppSizes.profileAvatar,
            child: ClipOval(
              child: EmployeePhoto(
                url: profile.photoUrl,
                fallback: ColoredBox(
                  color: theme.colorScheme.primaryContainer,
                  child: Center(
                    child: Text(
                      initials.toUpperCase(),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.fullName,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                AppText(
                  const {
                        'VACATION': 'Отпуск',
                        'SICK_LEAVE': 'Больничный',
                        'DAY_OFF': 'Выходной',
                      }[profile.workStatus] ??
                      'Работник',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileSection extends StatelessWidget {
  const _ProfileSection({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.md),
        for (var i = 0; i < children.length; i++) ...[
          children[i],
          if (i != children.length - 1) const SizedBox(height: AppSpacing.md),
        ],
      ],
    ),
  );
}

class _ProfileField extends StatelessWidget {
  const _ProfileField({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String? value;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.primary),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              if (value?.trim().isNotEmpty == true)
                SelectableText(value!, style: theme.textTheme.bodyLarge)
              else
                AppText(
                  'Не указано',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
