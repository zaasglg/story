import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/localized_widgets.dart';
import '../../app/design_tokens.dart';
import '../../core/storage/account_scope.dart';
import '../../core/widgets/record_details_sheet.dart';
import '../auth/data/auth_repository.dart';
import 'admin_form.dart';
import 'admin_resources.dart';

final salaryAccountProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>?, String>((ref, workerId) async {
      ref.watch(accountScopeProvider);
      final response = await ref
          .watch(apiClientProvider)
          .dio
          .get<dynamic>('/admin/workers/$workerId/salary-account');
      return response.data == null
          ? null
          : Map<String, dynamic>.from(response.data as Map);
    });

final ownSalaryAccountProvider =
    FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
      ref.watch(accountScopeProvider);
      final response = await ref
          .watch(apiClientProvider)
          .dio
          .get<dynamic>('/workers/me/salary-account');
      return response.data == null
          ? null
          : Map<String, dynamic>.from(response.data as Map);
    });

class WorkerSalaryAccount extends ConsumerStatefulWidget {
  const WorkerSalaryAccount({
    required this.workerId,
    required this.workerName,
    this.canEdit = false,
    super.key,
  }) : own = false;

  const WorkerSalaryAccount.own({super.key})
    : workerId = '',
      workerName = '',
      canEdit = false,
      own = true;
  final String workerId;
  final String workerName;
  final bool canEdit;
  final bool own;

  @override
  ConsumerState<WorkerSalaryAccount> createState() =>
      _WorkerSalaryAccountState();
}

class _WorkerSalaryAccountState extends ConsumerState<WorkerSalaryAccount> {
  FutureProvider<Map<String, dynamic>?> get _accountProvider => widget.own
      ? ownSalaryAccountProvider
      : salaryAccountProvider(widget.workerId);

  bool _visible = false;
  bool _deleting = false;
  String? _error;

  Future<void> _edit(Map<String, dynamic>? account) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminForm(
          title: 'Зарплатный счёт',
          endpoint: '/admin/workers/${widget.workerId}/salary-account',
          method: 'PUT',
          initial: account ?? {'account_holder': widget.workerName},
          fields: const [
            AdminField('bank_name', 'Банк', maxLength: 255),
            AdminField('iban', 'IBAN', minLength: 1, maxLength: 80),
            AdminField('account_holder', 'ФИО владельца счёта', maxLength: 255),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      setState(() => _visible = false);
      ref.invalidate(salaryAccountProvider(widget.workerId));
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Удалить зарплатный счёт?'),
        content: const AppText(
          'Для следующих переводов реквизиты нужно будет добавить заново.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const AppText('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .delete<dynamic>('/admin/workers/${widget.workerId}/salary-account');
      if (mounted) {
        setState(() => _visible = false);
        ref.invalidate(salaryAccountProvider(widget.workerId));
      }
    } catch (error) {
      if (mounted) setState(() => _error = adminError(error));
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) => widget.own
      ? _OwnSalaryCard(
          account: ref.watch(_accountProvider),
          visible: _visible,
          onToggle: () => setState(() => _visible = !_visible),
          onRetry: () => ref.invalidate(_accountProvider),
        )
      : Material(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Icon(
                        LucideIcons.landmark,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppText(
                        'Зарплатный счёт',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                ref
                    .watch(_accountProvider)
                    .when(
                      loading: () => const LinearProgressIndicator(),
                      error: (error, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const AppText('Не удалось загрузить реквизиты'),
                          TextButton(
                            onPressed: () => ref.invalidate(_accountProvider),
                            child: const AppText('Повторить'),
                          ),
                        ],
                      ),
                      data: (account) {
                        if (account == null) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const AppText('Реквизиты не добавлены'),
                              if (widget.own)
                                const AppText(
                                  'Реквизиты добавляет руководитель.',
                                ),
                              if (widget.canEdit)
                                TextButton.icon(
                                  onPressed: () => _edit(null),
                                  icon: const Icon(LucideIcons.plus),
                                  label: const AppText('Добавить счёт'),
                                ),
                            ],
                          );
                        }
                        final iban = account['iban'] as String;
                        final masked = iban.length < 6
                            ? '••••'
                            : '${iban.substring(0, 2)} •••• ${iban.substring(iban.length - 4)}';
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            RecordDetailField(
                              label: 'Банк',
                              value: '${account['bank_name']}',
                            ),
                            RecordDetailField(
                              label: 'IBAN',
                              value: _visible ? iban : masked,
                            ),
                            RecordDetailField(
                              label: 'Владелец',
                              value: '${account['account_holder']}',
                            ),
                            const Divider(height: AppSpacing.lg),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xs,
                              children: [
                                TextButton.icon(
                                  onPressed: () =>
                                      setState(() => _visible = !_visible),
                                  icon: Icon(
                                    _visible
                                        ? LucideIcons.eyeOff
                                        : LucideIcons.eye,
                                  ),
                                  label: AppText(
                                    _visible ? 'Скрыть' : 'Показать',
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () async {
                                    await Clipboard.setData(
                                      ClipboardData(text: iban),
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: AppText('IBAN скопирован'),
                                        ),
                                      );
                                    }
                                  },
                                  icon: const Icon(LucideIcons.copy),
                                  label: const AppText('Копировать'),
                                ),
                                if (widget.canEdit) ...[
                                  TextButton(
                                    onPressed: _deleting
                                        ? null
                                        : () => _edit(account),
                                    child: const AppText('Изменить'),
                                  ),
                                  TextButton(
                                    onPressed: _deleting ? null : _delete,
                                    style: TextButton.styleFrom(
                                      foregroundColor: Theme.of(context)
                                          .colorScheme
                                          .error,
                                    ),
                                    child: const AppText('Удалить'),
                                  ),
                                ],
                              ],
                            ),
                            if (_error != null)
                              AppText(
                                _error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
              ],
            ),
          ),
        );
}

class _OwnSalaryCard extends StatelessWidget {
  const _OwnSalaryCard({
    required this.account,
    required this.visible,
    required this.onToggle,
    required this.onRetry,
  });
  final AsyncValue<Map<String, dynamic>?> account;
  final bool visible;
  final VoidCallback onToggle;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.creditCard, color: theme.colorScheme.primary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppText(
                  'Мой зарплатный счёт',
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          account.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppText('Не удалось загрузить реквизиты'),
                TextButton(
                  onPressed: onRetry,
                  child: const AppText('Повторить'),
                ),
              ],
            ),
            data: (data) {
              if (data == null) {
                return const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText('Реквизиты не добавлены'),
                    SizedBox(height: AppSpacing.sm),
                    AppText('Реквизиты добавляет руководитель.'),
                  ],
                );
              }
              final iban = '${data['iban']}';
              final mask = iban.length < 6
                  ? '••••'
                  : '${iban.substring(0, 2)} •••• ${iban.substring(iban.length - 4)}';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppText(
                    'Банк',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${data['bank_name']}',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          'IBAN',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SelectableText(
                          visible ? iban : mask,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppText(
                    'Владелец',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SelectableText(
                    '${data['account_holder']}',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: onToggle,
                        icon: Icon(
                          visible ? LucideIcons.eyeOff : LucideIcons.eye,
                        ),
                        label: AppText(visible ? 'Скрыть' : 'Показать'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: iban));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: AppText('IBAN скопирован'),
                              ),
                            );
                          }
                        },
                        icon: const Icon(LucideIcons.copy),
                        label: const AppText('Копировать'),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
