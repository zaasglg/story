import '../../core/widgets/lazy_record_list.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme.dart';
import '../../app/design_tokens.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/localization/work_duration.dart';
import '../../core/widgets/finance_summary.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/data/auth_repository.dart';
import '../../core/storage/account_scope.dart';

final workDaysProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, path) async {
      ref.watch(accountScopeProvider);
      final response = await ref
          .watch(apiClientProvider)
          .dio
          .get<List<dynamic>>(path);
      return response.data!.cast<Map<String, dynamic>>();
    });

class WorkScreen extends ConsumerWidget {
  const WorkScreen({required this.path, super.key});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = workDaysProvider(path);
    return ref
        .watch(provider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: FilledButton(
              onPressed: () => ref.invalidate(provider),
              child: const AppText('Қайта жүктеу'),
            ),
          ),
          data: (days) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(provider);
              await ref.read(provider.future);
            },
            child: LazyRecordList(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSizes.navigationHeight + AppSpacing.xl,
              ),
              header: [
                const AppText(
                  'Учёт смен',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                AppText(
                  path.startsWith('/workers/me/')
                      ? 'Здесь записаны ваши рабочие дни, часы и выполненный объём.'
                      : 'Учёт рабочих дней сотрудника: часы, объём и подтверждение.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                if (days.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: AppText(
                      'Смен пока нет. После внесения рабочего дня администратором запись появится здесь.',
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
              footer: [
                if (days.any((day) => day.containsKey('daily_earnings')))
                  Padding(
                    padding: EdgeInsets.fromLTRB(4, 12, 4, 20),
                    child: AppText(
                      'Расчёт за смену — стоимость выполненной работы. Это не выплата. Подтверждённые смены используются для расчёта зарплаты; начисления и выданные деньги смотрите в разделе «Финансы».',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
              itemCount: days.length,
              itemBuilder: (_, index) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Material(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  child: _ShiftCard(day: days[index]),
                ),
              ),
            ),
          ),
        );
  }
}

class _ShiftCard extends StatelessWidget {
  const _ShiftCard({required this.day});
  final Map<String, dynamic> day;

  String number(Object? value) {
    final parsed = num.tryParse('$value');
    return parsed == null
        ? '—'
        : parsed
              .toString()
              .replaceFirst(RegExp(r'\.0+$'), '')
              .replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) {
    final status = day['status'];
    final label = switch (status) {
      'APPROVED' => 'Подтверждено',
      'DRAFT' => 'Не подтверждено',
      'REJECTED' => 'Отклонено',
      _ => 'Статус неизвестен',
    };
    final color = switch (status) {
      'APPROVED' => AppColors.tertiary,
      'REJECTED' => AppColors.error,
      _ => AppColors.secondary,
    };
    final date = DateTime.tryParse('${day['work_date']}');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  date == null
                      ? '—'
                      : '${MaterialLocalizations.of(context).formatShortMonthDay(date)} ${date.year}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: AppText(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            day['object_name'] as String? ?? tr(context, 'Объект не указан'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _metric(
                  context,
                  LucideIcons.clock,
                  'Часы',
                  workDuration(day['hours'], minutes: day['worked_minutes']),
                ),
              ),
              Expanded(
                child: _metric(
                  context,
                  LucideIcons.package,
                  'Объём',
                  '${number(day['m3'])} м³',
                ),
              ),
            ],
          ),
          if (day.containsKey('daily_earnings')) ...[
            const SizedBox(height: 4),
            FinanceLine(
              'Расчёт за смену',
              day['daily_earnings'],
              '${day['currency']}',
              strong: true,
            ),
            if (status != 'APPROVED')
              AppText(
                status == 'REJECTED'
                    ? 'Отклонённая смена не входит в расчёт зарплаты.'
                    : 'Предварительная сумма. Смена ещё не подтверждена.',
                style: TextStyle(fontSize: 12, height: 1.4, color: color),
              ),
          ],
        ],
      ),
    );
  }

  Widget _metric(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) => Row(
    children: [
      Icon(icon, size: 17, color: AppColors.onSurfaceVariant),
      const SizedBox(width: 7),
      Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(
              label,
              style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 3),
            AppText(
              value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ],
  );
}
