import '../../app/theme.dart';
import '../../app/design_tokens.dart';

import 'package:material_ui/material_ui.dart';

import '../localization/localized_widgets.dart';

String financeAmount(Object? value, String currency) {
  final raw = value is double && value.isFinite
      ? value.toStringAsFixed(2)
      : '$value';
  final match = RegExp(r'^(-?)(\d+)(?:\.(\d+))?$').firstMatch(raw);
  if (match == null) return '—';
  final fraction = (match[3] ?? '').padRight(3, '0');
  var minor =
      BigInt.parse(match[2]!) * BigInt.from(100) +
      BigInt.parse(fraction.substring(0, 2));
  if (int.parse(fraction[2]) >= 5) minor += BigInt.one;
  final integer = (minor ~/ BigInt.from(100)).toString();
  final decimal = (minor % BigInt.from(100)).toString().padLeft(2, '0');
  final whole =
      '${match[1] == '-' && minor != BigInt.zero ? '-' : ''}${integer.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (match) => '${match[1]}\u00a0')}';
  final unit =
      const {'RUB': '₽', 'KZT': '₸', 'USD': '\$', 'EUR': '€'}[currency] ??
      currency;
  return '$whole,$decimal\u00a0$unit';
}

class FinanceLine extends StatelessWidget {
  const FinanceLine(
    this.label,
    this.value,
    this.currency, {
    this.strong = false,
    this.onTap,
    super.key,
  });
  final String label;
  final Object? value;
  final String currency;
  final bool strong;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final style = Theme.of(context).textTheme.bodyLarge!.copyWith(
            fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          );
          final amount = financeAmount(value, currency);
          final measurement = TextPainter(
            text: TextSpan(text: amount, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 1,
          )..layout();
          final stacked =
              constraints.maxWidth < 300 ||
              measurement.width > (constraints.maxWidth - AppSpacing.md) / 2;
          measurement.dispose();
          final caption = AppText(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: strong ? AppColors.onSurface : AppColors.onSurfaceVariant,
              fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
            ),
          );
          final number = FittedBox(
            fit: BoxFit.scaleDown,
            alignment: stacked ? Alignment.centerLeft : Alignment.centerRight,
            child: Text(amount, maxLines: 1, softWrap: false, style: style),
          );
          final line = stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    caption,
                    const SizedBox(height: AppSpacing.xs),
                    number,
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: caption),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: number),
                  ],
                );
          if (onTap == null) return line;
          return Row(
            children: [
              Expanded(child: line),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right,
                size: AppSpacing.lg,
                color: AppColors.onSurfaceVariant,
              ),
            ],
          );
        },
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      label: '$label: открыть историю',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.touchTarget),
        child: InkWell(
          key: ValueKey('finance_history_$label'),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: onTap,
          child: content,
        ),
      ),
    );
  }
}

class FinanceSummary extends StatelessWidget {
  const FinanceSummary({
    required this.currency,
    required this.title,
    required this.value,
    required this.explanation,
    required this.children,
    this.negative = false,
    super.key,
  });
  final String currency;
  final String title;
  final Object? value;
  final String explanation;
  final List<Widget> children;
  final bool negative;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.finance,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: AppText(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(currency, style: theme.textTheme.labelMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              financeAmount(value, currency),
              style: theme.textTheme.headlineLarge?.copyWith(
                color: negative ? scheme.error : scheme.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppText(
            explanation,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Divider(
            color: AppColors.financeInk.withValues(alpha: .12),
            thickness: 1,
          ),
          const SizedBox(height: AppSpacing.sm),
          ...children,
        ],
      ),
    );
  }
}

class PayrollSummary extends StatelessWidget {
  const PayrollSummary({required this.row, this.onHistorySelected, super.key});
  final Map<String, dynamic> row;
  final ValueChanged<String>? onHistorySelected;
  @override
  Widget build(BuildContext context) {
    final currency = '${row['currency']}';
    final remaining = num.tryParse('${row['remaining']}') ?? 0;
    final issued =
        (num.tryParse('${row['advance']}') ?? 0) +
        (num.tryParse('${row['payment']}') ?? 0);
    return FinanceSummary(
      currency: currency,
      title: remaining < 0 ? 'Отрицательный баланс' : 'Осталось выплатить',
      value: row['remaining'],
      negative: remaining < 0,
      explanation: remaining < 0
          ? 'Удержания и выданные суммы превышают зарплату и бонусы.'
          : 'Начислено за месяц минус аванс и остальные выплаты.',
      children: [
        FinanceLine(
          'Начислено за месяц',
          row['monthly_pay'],
          currency,
          strong: true,
        ),
        FinanceLine('Уже выдано', issued, currency, strong: true),
        const Divider(height: 20, thickness: .5),
        AppText(
          'Из чего складывается начисление',
          style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        FinanceLine(
          'Зарплата',
          row['salary'],
          currency,
          onTap: onHistorySelected == null
              ? null
              : () => onHistorySelected!('SALARY'),
        ),
        FinanceLine(
          'Надбавка',
          row['bonus'],
          currency,
          onTap: onHistorySelected == null
              ? null
              : () => onHistorySelected!('BONUS'),
        ),
        FinanceLine(
          'Удержание',
          row['deduction'] ?? 0,
          currency,
          onTap: onHistorySelected == null
              ? null
              : () => onHistorySelected!('DEDUCTION'),
        ),
        FinanceLine(
          'Штраф',
          row['penalty'],
          currency,
          onTap: onHistorySelected == null
              ? null
              : () => onHistorySelected!('PENALTY'),
        ),
        const Divider(height: 20, thickness: .5),
        AppText(
          'Что уже выдано',
          style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        FinanceLine('Аванс', row['advance'], currency),
        FinanceLine('Остальные выплаты', row['payment'], currency),
      ],
    );
  }
}

class CompanyFinanceSummary extends StatelessWidget {
  const CompanyFinanceSummary({required this.row, super.key});
  final Map<String, dynamic> row;
  @override
  Widget build(BuildContext context) {
    final currency = '${row['currency']}';
    final negative = (num.tryParse('${row['net_profit']}') ?? 0) < 0;
    return FinanceSummary(
      currency: currency,
      title: negative ? 'Убыток' : 'Прибыль',
      value: negative
          ? (num.tryParse('${row['net_profit']}') ?? 0).abs()
          : row['net_profit'],
      negative: negative,
      explanation: 'Доходы минус расходы. Только подтверждённые операции.',
      children: [
        FinanceLine('Доходы', row['approved_revenue'], currency),
        FinanceLine('Расходы', row['approved_expenses'], currency),
        ExpenseBreakdown(row: row),
        const Divider(height: 16, thickness: .5),
        AppText(
          'Зарплатные начисления не включаются в расходы автоматически.',
          style: TextStyle(
            fontSize: 12,
            height: 1.4,
            color: AppColors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class ExpenseBreakdown extends StatelessWidget {
  const ExpenseBreakdown({required this.row, super.key});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final entries = (row['expense_breakdown'] as List?) ?? const [];
    if (entries.isEmpty) return const SizedBox.shrink();
    const labels = {
      'salary': 'Зарплата',
      'bonus': 'Бонусы',
      'material': 'Материалы',
      'transport': 'Транспорт',
      'equipment': 'Оборудование',
      'accommodation': 'Проживание',
      'food': 'Питание',
      'fuel': 'Топливо',
      'other': 'Прочее',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        AppText(
          'Расходы по категориям',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        for (final entry in entries)
          FinanceLine(
            labels[entry['category']] ?? 'Прочее',
            entry['amount'],
            '${row['currency']}',
          ),
      ],
    );
  }
}
