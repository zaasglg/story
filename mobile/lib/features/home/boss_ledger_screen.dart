import 'package:m1917/core/widgets/lazy_record_list.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import 'admin_form.dart';
import 'admin_resources.dart';
import 'management_repository.dart';

class BossLedgerDetails extends ConsumerStatefulWidget {
  const BossLedgerDetails({
    required this.entry,
    required this.workerName,
    super.key,
  });
  final Map<String, dynamic> entry;
  final String workerName;
  @override
  ConsumerState<BossLedgerDetails> createState() => _BossLedgerDetailsState();
}

class _BossLedgerDetailsState extends ConsumerState<BossLedgerDetails> {
  bool _opening = false;
  String get _path => '/boss/ledger/${widget.entry['id']}/corrections';

  Future<void> _correct() async {
    setState(() => _opening = true);
    try {
      // Re-read immediately before opening the editor. The server also compares
      // expected_amount under a lock to reject concurrent changes.
      ref.invalidate(managementListProvider(_path));
      final history = await ref.read(managementListProvider(_path).future);
      if (!mounted) return;
      final current = history.isEmpty
          ? widget.entry['amount']
          : history.last['new_amount'];
      final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => AdminForm(
            title: 'Корректировка начисления',
            endpoint: _path,
            idempotent: true,
            lockedFields: const {'expected_amount'},
            initial: {'expected_amount': current},
            fields: const [
              AdminField(
                'expected_amount',
                'Текущая сумма',
                kind: AdminFieldKind.number,
                min: 0,
              ),
              AdminField(
                'new_amount',
                'Новая сумма',
                kind: AdminFieldKind.number,
                min: 0,
              ),
              AdminField('reason', 'Причина корректировки', maxLength: 2000),
            ],
          ),
        ),
      );
      if (saved == true && mounted) ref.invalidate(managementListProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: AppText(adminError(error))));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('История начисления')),
    body: ref
        .watch(managementListProvider(_path))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(adminError(error)),
                TextButton(
                  onPressed: () =>
                      ref.invalidate(managementListProvider(_path)),
                  child: const AppText('Повторить'),
                ),
              ],
            ),
          ),
          data: (history) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: LazyRecordList(
                padding: const EdgeInsets.all(24),
                header: [
                  AppText(
                    widget.workerName,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  AppText(
                    '${adminValue(widget.entry['type'])} · ${widget.entry['period']}',
                    style: TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const AppText('Актуальная сумма'),
                          const SizedBox(height: 8),
                          SelectableText(
                            tr(
                              context,
                              '${history.isEmpty ? widget.entry['amount'] : history.last['new_amount']} ${widget.entry['currency']}',
                            ),
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 12),
                          AppText(
                            'Исходное начисление: ${widget.entry['amount']} ${widget.entry['currency']}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _opening ? null : _correct,
                    icon: const Icon(LucideIcons.filePenLine),
                    label: AppText(
                      _opening ? 'Загрузка…' : 'Внести корректировку',
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppText(
                    'Укажите основание изменения. Сумма 0 отменяет начисление. Исходная запись и все корректировки сохраняются.',
                    style: TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 28),
                  AppText(
                    'История корректировок',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  if (history.isEmpty) const AppText('Корректировок пока нет.'),
                ],
                footer: [],
                itemCount: history.length,
                itemBuilder: (context, index) {
                  final row = history[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText(
                              'Изменение №${row['revision']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            AppText(
                              '${row['expected_amount']} → ${row['new_amount']} ${widget.entry['currency']}',
                            ),
                            const SizedBox(height: 8),
                            SelectableText(tr(context, '${row['reason']}')),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
  );
}
