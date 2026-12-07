import '../views/widgets/app_brand.dart';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/widget_previews.dart';

import '../../app/design_tokens.dart';
import '../localization/employee_identity.dart';
import '../localization/localized_widgets.dart';
import 'employee_photo.dart';

abstract final class PassColors {
  static const gold = Color(0xFFD6A342);
  static const blue = Color(0xFF1767AC);
}

class EmployeePass extends StatelessWidget {
  const EmployeePass({
    required this.data,
    this.role = 'Работник',
    this.qr,
    this.status,
    super.key,
  });
  final Map<String, dynamic> data;
  final String role;
  final Widget? qr;
  final Widget? status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;
    final name = '${data['full_name'] ?? '—'}';
    final city =
        const {
          'Lipetsk': 'Липецк',
          'Kursk': 'Курск',
          'Voronezh': 'Воронеж',
          'Belgorod': 'Белгород',
          'Oryol': 'Орёл',
          'Orel': 'Орёл',
        }[data['city']] ??
        data['city'];
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact =
              constraints.maxWidth < 310 ||
              MediaQuery.textScalerOf(context).scale(14) > 18;
          final details = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: text.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.5,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              AppText(
                role,
                style: text.titleSmall?.copyWith(
                  color: PassColors.blue,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (data['brigade'] != null)
                Text('${data['brigade']}', style: text.bodyMedium),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _PassLine(
                          icon: LucideIcons.mapPin,
                          value: '${city ?? '—'}',
                        ),
                        _PassLine(
                          icon: LucideIcons.contact,
                          value: '${data['employee_id'] ?? '—'}',
                        ),
                        _PassLine(
                          icon: LucideIcons.fingerprint,
                          value:
                              'ИИН: ${employeeIdentityValue('iin', data['iin'])}',
                        ),
                        if (data['phone'] != null)
                          _PassLine(
                            icon: LucideIcons.phone,
                            value: '${data['phone']}',
                          ),
                      ],
                    ),
                  ),
                  if (!compact && qr != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    SizedBox(
                      width: AppSizes.profileAvatar,
                      height: AppSizes.profileAvatar,
                      child: qr,
                    ),
                  ],
                ],
              ),
            ],
          );
          final photo = ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: SizedBox(
              width: compact
                  ? AppSizes.profileAvatar
                  : AppSizes.summaryCellWidth,
              height: compact
                  ? AppSizes.profileAvatar * 1.5
                  : AppSizes.summaryCellWidth * 1.5,
              child: ColoredBox(
                color: colors.surfaceContainerHigh,
                child: EmployeePhoto(
                  fit: BoxFit.contain,
                  url: data['photo_url'] as String?,
                  fallback: ColoredBox(
                    color: colors.surfaceContainerHigh,
                    child: Center(
                      child: Icon(
                        LucideIcons.userRound,
                        size: AppSizes.brandMark,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _PassMark(),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ATLAS HOLDING',
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        AppText(
                          'Бір команда. Бір мақсат!',
                          style: text.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (MediaQuery.textScalerOf(context).scale(14) <= 18 &&
                      data['rating'] != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Column(
                      children: [
                        AppText('Рейтинг', style: text.labelSmall),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.star,
                              color: PassColors.gold,
                              size: AppSpacing.lg,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              '${data['rating']}',
                              style: text.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              if (MediaQuery.textScalerOf(context).scale(14) > 18 &&
                  data['rating'] != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '★ ${data['rating']}',
                    style: text.titleLarge?.copyWith(color: PassColors.gold),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  photo,
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: details),
                ],
              ),
              if (compact && qr != null) ...[
                const SizedBox(height: AppSpacing.md),
                Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: AppSizes.summaryCellWidth,
                    height: AppSizes.summaryCellWidth,
                    child: qr,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              const Divider(),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.md,
                children: [
                  _PassFact(
                    icon: LucideIcons.building2,
                    label: 'Компания',
                    value: '${data['company_name'] ?? 'Atlas Holding'}',
                  ),
                  _PassFact(
                    icon: LucideIcons.calendarDays,
                    label: 'Действует с',
                    value: _date(data['valid_from']),
                  ),
                  _PassFact(
                    icon: LucideIcons.clock3,
                    label: 'Действует до',
                    value: _date(data['valid_until']),
                  ),
                ],
              ),
              if (data['object_name'] != null) ...[
                const SizedBox(height: AppSpacing.md),
                _PassLine(
                  icon: LucideIcons.hardHat,
                  value: '${data['object_name']}',
                ),
              ],
              if (status != null) ...[
                const SizedBox(height: AppSpacing.md),
                status!,
              ],
            ],
          );
        },
      ),
    );
  }
}

String _date(Object? value) {
  final date = DateTime.tryParse('$value');
  if (date == null) return '—';
  return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
}

class _PassMark extends StatelessWidget {
  const _PassMark();
  @override
  Widget build(BuildContext context) =>
      const AtlasBrandMark(color: PassColors.gold, size: AppSpacing.xxl);
}

class _PassLine extends StatelessWidget {
  const _PassLine({required this.icon, required this.value});
  final IconData icon;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: AppSpacing.md, color: PassColors.blue),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(value, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    ),
  );
}

class _PassFact extends StatelessWidget {
  const _PassFact({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: PassColors.blue, size: AppSpacing.lg),
      const SizedBox(width: AppSpacing.sm),
      Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(label, style: Theme.of(context).textTheme.labelSmall),
            Text(value, style: Theme.of(context).textTheme.labelLarge),
          ],
        ),
      ),
    ],
  );
}

@Preview(name: 'Employee pass', size: Size(400, 600))
Widget employeePassPreview() => const MaterialApp(
  home: Scaffold(
    body: EmployeePass(
      data: {
        'full_name': 'Оразғали Асан',
        'employee_id': '15487',
        'iin': '900101300123',
        'city': 'Lipetsk',
        'rating': '4.8',
        'brigade': 'Бригада №2',
        'valid_from': '2024-09-12',
        'valid_until': '2031-10-18',
      },
    ),
  ),
);
