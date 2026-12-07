import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';

String groupedIban(Object? value) =>
    RegExp(r'.{1,4}')
        .allMatches('${value ?? ''}'.replaceAll(RegExp(r'\s'), ''))
        .map((part) => part[0])
        .join(' ');

class CompanyBankDetails extends StatelessWidget {
  const CompanyBankDetails({required this.account, super.key});
  final Map<String, dynamic> account;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.executiveHeader,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  LucideIcons.landmark,
                  color: AppColors.finance,
                  size: AppSpacing.xl,
                ),
                const SizedBox(height: AppSpacing.md),
                AppText(
                  'Счёт компании',
                  style: text.labelMedium?.copyWith(
                    color: AppColors.navigationMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${account['name'] ?? ''}',
                  style: text.headlineSmall?.copyWith(
                    color: AppColors.onNavigation,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  groupedIban(account['iban']),
                  style: text.bodyLarge?.copyWith(
                    color: AppColors.onNavigation,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText('Реквизиты счёта', style: text.titleSmall),
                const SizedBox(height: AppSpacing.md),
                Text('IBAN', style: text.labelSmall),
                const SizedBox(height: AppSpacing.xs),
                SelectableText(
                  groupedIban(account['iban']),
                  style: text.bodyLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  icon: const Icon(LucideIcons.copy, size: AppSpacing.md),
                  label: const AppText('Копировать IBAN'),
                  onPressed: () async {
                    try {
                      await Clipboard.setData(
                        ClipboardData(text: '${account['iban'] ?? ''}'),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: AppText('IBAN скопирован')),
                        );
                      }
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: AppText('Не удалось скопировать IBAN'),
                          ),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
