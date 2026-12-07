import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/finance_summary.dart';
import 'admin_resources.dart';

const paymentTypes = <String?, String>{
  null: 'Все',
  'BONUS': 'Бонусы',
  'PENALTY': 'Штрафы',
  'ADVANCE': 'Авансы',
  'PAYMENT': 'Выплаты',
  'SALARY': 'Зарплата',
};

class PaymentTypeTabs extends StatelessWidget {
  const PaymentTypeTabs({
    required this.selected,
    required this.onChanged,
    super.key,
  });
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    key: ValueKey(selected),
    length: paymentTypes.length,
    initialIndex: paymentTypes.keys.toList().indexOf(selected),
    child: Material(
      color: AppColors.executiveHeader,
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        labelColor: Colors.white,
        unselectedLabelColor: AppColors.navigationMuted,
        indicatorColor: Colors.white,
        dividerColor: Colors.transparent,
        onTap: (index) => onChanged(paymentTypes.keys.elementAt(index)),
        tabs: [
          for (final entry in paymentTypes.entries)
            Tab(
              key: ValueKey('payment_tab_${entry.key ?? 'all'}'),
              child: AppText(entry.value),
            ),
        ],
      ),
    ),
  );
}

class PaymentSummary extends StatelessWidget {
  const PaymentSummary({required this.record, super.key});
  final Map<String, dynamic> record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final type = record['type'];
    final pending = record['status'] == 'PENDING_BOSS';
    final rejected =
        record['status'] == 'REJECTED' || record['status'] == 'CANCELLED';
    final color = rejected
        ? AppColors.error
        : pending
        ? theme.colorScheme.primary
        : AppColors.success;
    final period = DateTime.tryParse('${record['period']}');
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${type == 'PENALTY'
                ? '−'
                : type == 'BONUS'
                ? '+'
                : ''}${financeAmount(record['amount'], '${record['currency']}')}',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: type == 'PENALTY'
                  ? AppColors.error
                  : theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppText(adminValue(type), style: theme.textTheme.bodyMedium),
              if (period != null)
                Text(
                  MaterialLocalizations.of(context).formatMonthYear(period),
                  style: theme.textTheme.bodySmall,
                ),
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
                  pending ? 'На одобрении' : adminValue(record['status']),
                  style: theme.textTheme.labelMedium?.copyWith(color: color),
                ),
              ),
            ],
          ),
          if (record['reason'] != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              '${record['reason']}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
