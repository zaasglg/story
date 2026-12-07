import '../../core/widgets/lazy_record_list.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/localization/localized_widgets.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'work_screen.dart';
import '../../core/widgets/material_month_selector.dart';
import '../../core/widgets/finance_summary.dart';
import '../../core/localization/date_time_format.dart';
import '../../app/theme.dart';
import '../../app/design_tokens.dart';

class OwnFinanceScreen extends ConsumerStatefulWidget {
  const OwnFinanceScreen({super.key});

  @override
  ConsumerState<OwnFinanceScreen> createState() => _OwnFinanceScreenState();
}

class _OwnFinanceScreenState extends ConsumerState<OwnFinanceScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  int tab = 0;
  String? historyType;

  void openHistory(String type) => setState(() {
    historyType = type;
    tab = 1;
  });

  @override
  Widget build(BuildContext context) {
    final period = '${month.year}-${month.month.toString().padLeft(2, '0')}-01';
    final path = tab == 0
        ? '/workers/me/finance?period=$period'
        : '/workers/me/finance/history?period=$period';
    final provider = workDaysProvider(path);
    return Column(
      children: [
        MaterialMonthSelector(
          value: month,
          onChanged: (date) => setState(() => month = date),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              selected: {tab},
              segments: const [
                ButtonSegment(value: 0, label: AppText('Сводка')),
                ButtonSegment(value: 1, label: AppText('История выплат')),
              ],
              onSelectionChanged: (value) => setState(() {
                tab = value.first;
                historyType = null;
              }),
            ),
          ),
        ),
        Expanded(
          child: ref
              .watch(provider)
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: FilledButton(
                    onPressed: () => ref.invalidate(provider),
                    child: const AppText('Қайта жүктеу'),
                  ),
                ),
                data: (rows) {
                  final visibleRows = historyType == null
                      ? rows
                      : rows
                            .where((row) => row['type'] == historyType)
                            .toList();
                  return RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(provider);
                      await ref.read(provider.future);
                    },
                    child: LazyRecordList(
                      key: ValueKey(path),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.md,
                        AppSpacing.md,
                        AppSizes.navigationHeight + AppSpacing.xl,
                      ),
                      header: [
                        AppText(
                          tab == 0 ? 'Мои выплаты' : 'История выплат',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        AppText(
                          tab == 0
                              ? 'Только подтверждённые начисления и выплаты за выбранный месяц.'
                              : 'Все подтверждённые операции за выбранный месяц.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (tab == 1 && historyType != null) ...[
                          Align(
                            alignment: Alignment.centerLeft,
                            child: InputChip(
                              key: const ValueKey('finance_history_filter'),
                              label: AppText(_historyTypeLabel(historyType!)),
                              deleteIcon: const Icon(LucideIcons.x, size: 18),
                              onDeleted: () =>
                                  setState(() => historyType = null),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        if (visibleRows.isEmpty)
                          ListTile(
                            title: AppText(
                              tab == 0
                                  ? 'За этот месяц начислений и выплат пока нет.'
                                  : historyType == null
                                  ? 'За этот месяц операций пока нет.'
                                  : 'В этой категории за выбранный месяц операций нет.',
                            ),
                          ),
                      ],
                      itemCount: visibleRows.length,
                      itemBuilder: (_, index) => tab == 0
                          ? PayrollSummary(
                              row: visibleRows[index],
                              onHistorySelected: openHistory,
                            )
                          : Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: Material(
                                color: AppColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.lg,
                                ),
                                child: _PaymentRow(row: visibleRows[index]),
                              ),
                            ),
                    ),
                  );
                },
              ),
        ),
      ],
    );
  }
}

String _historyTypeLabel(String type) => switch (type) {
  'SALARY' => 'Зарплата',
  'BONUS' => 'Надбавка',
  'DEDUCTION' => 'Удержание',
  'PENALTY' => 'Штраф',
  _ => type,
};

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final type = '${row['type']}';
    final amount = num.tryParse('${row['amount']}') ?? 0;
    final negative = type == 'PENALTY';
    final cancelled = amount == 0;
    final color = cancelled
        ? AppColors.onSurfaceVariant
        : negative
        ? AppColors.error
        : AppColors.tertiary;
    final icon = switch (type) {
      'SALARY' => LucideIcons.wallet,
      'BONUS' => LucideIcons.award,
      'DEDUCTION' => LucideIcons.circleMinus,
      'PENALTY' => LucideIcons.circleMinus,
      'ADVANCE' => LucideIcons.banknote,
      _ => LucideIcons.receiptText,
    };
    final formatted = financeAmount(amount, '${row['currency']}');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: AppText(
                        _typeLabel(type),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          cancelled
                              ? formatted
                              : '${negative ? '−' : '+'} $formatted',
                          maxLines: 1,
                          style: TextStyle(
                            color: color,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                AppText(
                  formatDateTimeValue(row['created_at']),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                if ('${row['reason']}'.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    '${row['reason']}',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
                if (row['corrected'] == true) ...[
                  const SizedBox(height: 5),
                  AppText(
                    'Сумма скорректирована',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _typeLabel(String type) => switch (type) {
    'SALARY' => 'Зарплата',
    'BONUS' => 'Надбавка',
    'DEDUCTION' => 'Удержание',
    'PENALTY' => 'Штраф',
    'ADVANCE' => 'Аванс',
    'PAYMENT' => 'Выплата',
    _ => type,
  };
}
