import '../../core/widgets/lazy_record_list.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/localization/localized_widgets.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'work_screen.dart';
import '../../app/theme.dart';
import '../../app/design_tokens.dart';
import '../../core/widgets/employee_photo.dart';

class OwnEquipmentScreen extends ConsumerWidget {
  const OwnEquipmentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = workDaysProvider('/workers/me/equipment');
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
          data: (issues) => RefreshIndicator(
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
                AppText(
                  'Моё оборудование',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                const AppText('Выданный инвентарь и история возвратов'),
                const SizedBox(height: AppSpacing.md),
                if (issues.isEmpty)
                  const ListTile(title: AppText('Берілген жабдық жоқ')),
              ],
              itemCount: issues.length,
              itemBuilder: (_, index) {
                final issue = issues[index];
                return Card(
                  elevation: 0,
                  color: AppColors.surfaceContainerLow,
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: SizedBox(
                      width: 48,
                      height: 48,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: EmployeePhoto(
                          url: issue['equipment_photo_url'] as String?,
                          fallback: const Icon(LucideIcons.hardHat),
                        ),
                      ),
                    ),
                    title: AppText(
                      '${issue['equipment_name']} × ${issue['quantity']}',
                    ),
                    subtitle: AppText(
                      '${issue['issue_date']}${issue['return_date'] == null ? '' : ' — ${issue['return_date']}'}',
                    ),
                    trailing: AppText(
                      issue['return_date'] == null ? 'Берілді' : 'Қайтарылды',
                    ),
                  ),
                );
              },
            ),
          ),
        );
  }
}
