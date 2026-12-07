import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../auth/application/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/domain/auth_user.dart';
import 'management_repository.dart';

class WorkerPermitsTab extends ConsumerStatefulWidget {
  const WorkerPermitsTab({required this.workerId, super.key});
  final String workerId;

  @override
  ConsumerState<WorkerPermitsTab> createState() => _WorkerPermitsTabState();
}

class _WorkerPermitsTabState extends ConsumerState<WorkerPermitsTab> {
  String? saving;
  String? error;

  Future<void> update(Map<String, dynamic> permit) async {
    final granted = permit['granted'] != true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: AppText(granted ? 'Выдать допуск?' : 'Отозвать допуск?'),
        content: Text('${permit['name']}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const AppText('Подтвердить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      saving = '${permit['code']}';
      error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .put<dynamic>(
            '/admin/workers/${widget.workerId}/permits/${permit['code']}',
            data: {'granted': granted},
          );
      ref.invalidate(
        managementListProvider('/admin/workers/${widget.workerId}/permits'),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Не удалось сохранить допуск. Повторите попытку.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = managementListProvider(
      '/admin/workers/${widget.workerId}/permits',
    );
    final canEdit =
        ref.watch(authControllerProvider).value?.role == UserRole.admin;
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(
              'Допуски к работам',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            if (error != null) ...[
              AppText(error!, style: TextStyle(color: colors.error)),
              const SizedBox(height: AppSpacing.sm),
            ],
            ref
                .watch(provider)
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Column(
                    children: [
                      const AppText('Не удалось загрузить допуски'),
                      TextButton(
                        onPressed: () => ref.invalidate(provider),
                        child: const AppText('Қайта жүктеу'),
                      ),
                    ],
                  ),
                  data: (permits) => Column(
                    children: [
                      for (final permit in permits)
                        Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            border: Border.all(color: colors.outlineVariant),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                permit['granted'] == true
                                    ? LucideIcons.circleCheck
                                    : LucideIcons.circleX,
                                color: permit['granted'] == true
                                    ? AppColors.success
                                    : colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${Localizations.localeOf(context).languageCode == 'kk' ? permit['name_kk'] : permit['name']}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    AppText(
                                      permit['granted'] == true
                                          ? 'Допуск выдан'
                                          : 'Допуск не выдан',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: permit['granted'] == true
                                                ? AppColors.success
                                                : colors.onSurfaceVariant,
                                          ),
                                    ),
                                    if (canEdit)
                                      TextButton(
                                        key: Key(
                                          'permit_${permit['code']}_toggle',
                                        ),
                                        onPressed: saving != null
                                            ? null
                                            : () => update(permit),
                                        child: AppText(
                                          saving == permit['code']
                                              ? 'Сохранение…'
                                              : permit['granted'] == true
                                              ? 'Отозвать'
                                              : 'Выдать допуск',
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
