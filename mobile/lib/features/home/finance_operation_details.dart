import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/finance_summary.dart';
import '../../core/widgets/record_details_sheet.dart';
import 'admin_resources.dart';

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/data/auth_repository.dart';

class FinanceOperationDetails extends StatelessWidget {
  const FinanceOperationDetails({
    required this.record,
    required this.names,
    required this.income,
    super.key,
  });
  final Map<String, dynamic> record;
  final Map<String, String> names;
  final bool income;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final approved = record['status'] == 'APPROVED';
    final details = <String, Object?>{
      'Объект': record['object_name'] ?? names['${record['object_id']}'],
      'Город':
          record['city_name'] ??
          record['city'] ??
          names['${record['city_id']}'],
      income ? 'Дата дохода' : 'Дата расхода':
          record[income ? 'revenue_date' : 'expense_date'],
      'Получатель': record['recipient'],
      'Категория': record['category'],
    };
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
                Row(
                  children: [
                    Icon(
                      income
                          ? LucideIcons.arrowDownLeft
                          : LucideIcons.arrowUpRight,
                      color: AppColors.finance,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    AppText(
                      income ? 'Доход' : 'Расход',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppColors.onNavigation,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  financeAmount(
                    record['amount'],
                    '${record['currency'] ?? 'RUB'}',
                  ),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: AppColors.onNavigation,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: approved
                        ? AppColors.successContainer
                        : theme.colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: AppText(
                    adminValue(record['status']),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: approved
                          ? AppColors.success
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _DetailsBlock(
            title: 'Детали операции',
            children: [
              for (final entry in details.entries)
                if (entry.value != null && '${entry.value}'.trim().isNotEmpty)
                  RecordDetailField(
                    label: entry.key,
                    value: adminValue(entry.value),
                  ),
            ],
          ),
          for (final entry in const {
            'comment': 'Комментарий',
            'change_reason': 'Причина операции',
            'attachment_url': 'Документ',
            'receipt_url': 'Чек',
          }.entries)
            if (record[entry.key] != null &&
                '${record[entry.key]}'.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              _DetailsBlock(
                title: entry.value,
                children: [
                  const SizedBox(height: AppSpacing.sm),
                  if ((entry.key == 'receipt_url' ||
                          entry.key == 'attachment_url') &&
                      '${record[entry.key]}'.startsWith('/finance/receipts/'))
                    FinanceAttachmentDownload(
                      path: '${record[entry.key]}',
                      receipt: entry.key == 'receipt_url',
                    )
                  else
                    SelectableText(
                      '${record[entry.key]}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: entry.key.endsWith('_url')
                            ? theme.colorScheme.primary
                            : null,
                      ),
                    ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}

class FinanceAttachmentDownload extends ConsumerWidget {
  const FinanceAttachmentDownload({
    required this.path,
    this.receipt = false,
    this.label,
    super.key,
  });
  final String? label;
  final String path;
  final bool receipt;

  @override
  Widget build(BuildContext context, WidgetRef ref) => OutlinedButton.icon(
    icon: const Icon(LucideIcons.download),
    label: AppText(label ?? (receipt ? 'Скачать чек' : 'Скачать документ')),
    onPressed: () async {
      try {
        final response = await ref
            .read(apiClientProvider)
            .dio
            .get<List<int>>(
              path,
              options: Options(responseType: ResponseType.bytes),
            );
        final type = response.headers.value('content-type') ?? '';
        final extension = type.contains('pdf')
            ? 'pdf'
            : type.contains('jpeg')
            ? 'jpg'
            : type.contains('webp')
            ? 'webp'
            : 'png';
        await FilePicker.saveFile(
          fileName: '${receipt ? 'receipt' : 'document'}.$extension',
          bytes: Uint8List.fromList(response.data!),
        );
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: AppText(
                receipt
                    ? 'Не удалось скачать чек.'
                    : 'Не удалось скачать документ.',
              ),
            ),
          );
        }
      }
    },
  );
}

class _DetailsBlock extends StatelessWidget {
  const _DetailsBlock({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(title, style: Theme.of(context).textTheme.titleSmall),
        ...children,
      ],
    ),
  );
}
