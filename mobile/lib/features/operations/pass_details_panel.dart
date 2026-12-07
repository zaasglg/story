import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/employee_photo.dart';
import '../home/worker_salary_account.dart';
import 'pass_rating_screen.dart';
import 'work_screen.dart';

class PassDetailsPanel extends StatefulWidget {
  const PassDetailsPanel({
    required this.data,
    required this.onEnlarge,
    super.key,
  });
  final Map<String, dynamic> data;
  final VoidCallback onEnlarge;

  @override
  State<PassDetailsPanel> createState() => _PassDetailsPanelState();
}

class _PassDetailsPanelState extends State<PassDetailsPanel> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final active = widget.data['status'] == 'ACTIVE';
    final master = widget.data['role'] == 'MASTER';
    final permissions = widget.data['permissions'] as List<dynamic>? ?? [];
    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DefaultTabController(
            length: master ? 2 : 4,
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: colors.onSurface,
              unselectedLabelColor: colors.onSurfaceVariant,
              indicatorColor: AppColors.executiveHeader,
              onTap: (value) =>
                  setState(() => tab = master && value == 1 ? 3 : value),
              tabs: [
                const Tab(child: AppText('Рұқсаттар')),
                if (!master) ...const [
                  Tab(child: AppText('Жабдықтар')),
                  Tab(child: AppText('Банк шоты')),
                ],
                const Tab(child: AppText('Тарих')),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: switch (tab) {
              1 => const _PassEquipment(),
              2 => const WorkerSalaryAccount.own(),
              3 => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _PanelHeading(
                    icon: LucideIcons.history,
                    title: 'Тарих',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => Scaffold(
                          appBar: AppBar(title: const AppText('Тарих')),
                          body: const SafeArea(
                            child: PassRatingScreen(isPass: false),
                          ),
                        ),
                      ),
                    ),
                    icon: const Icon(LucideIcons.star),
                    label: const AppText('Рейтинг'),
                  ),
                ],
              ),
              _ => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _PanelHeading(
                    icon: LucideIcons.shieldCheck,
                    title: 'Рұқсаттар',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (final permission in permissions)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.circleCheck,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: AppText(
                              permission == 'WORK_ENTRY'
                                  ? 'Кіруге рұқсат берілген'
                                  : '$permission',
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Icon(
                            LucideIcons.check,
                            color: AppColors.success,
                            size: AppSpacing.md,
                          ),
                        ],
                      ),
                    ),
                  if (!active)
                    const AppText(
                      'Жарамды жұмысқа рұқсат қажет. Әкімшіге хабарласыңыз.',
                    ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(LucideIcons.shield, color: colors.primary),
                        const SizedBox(width: AppSpacing.sm),
                        const Expanded(
                          child: AppText(
                            'QR екі минут жарамды және бір рет қолданылады.',
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (active) ...[
                    const SizedBox(height: AppSpacing.md),
                    FilledButton.icon(
                      onPressed: widget.onEnlarge,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.executiveHeader,
                        foregroundColor: AppColors.onNavigation,
                        minimumSize: const Size.fromHeight(
                          AppSizes.buttonHeight,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                      ),
                      icon: const Icon(LucideIcons.scanQrCode),
                      label: const AppText('Увеличить QR'),
                    ),
                  ],
                ],
              ),
            },
          ),
        ],
      ),
    );
  }
}

class _PanelHeading extends StatelessWidget {
  const _PanelHeading({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.successContainer,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Icon(icon, color: AppColors.success),
      ),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: AppText(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}

class _PassEquipment extends ConsumerWidget {
  const _PassEquipment();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = workDaysProvider('/workers/me/equipment');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PanelHeading(
          icon: LucideIcons.hardHat,
          title: 'Выданный инвентарь',
        ),
        const SizedBox(height: AppSpacing.md),
        ref
            .watch(provider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => TextButton(
                onPressed: () => ref.invalidate(provider),
                child: const AppText('Қайта жүктеу'),
              ),
              data: (items) => Column(
                children: [
                  if (items.isEmpty) const AppText('Берілген жабдық жоқ'),
                  for (final item in items)
                    Container(
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: ListTile(
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: SizedBox(
                            width: AppSizes.touchTarget,
                            height: AppSizes.touchTarget,
                            child: EmployeePhoto(
                              url: item['equipment_photo_url'] as String?,
                              fallback: const Icon(LucideIcons.hardHat),
                            ),
                          ),
                        ),
                        title: Text(
                          '${item['equipment_name']} × ${item['quantity']}',
                        ),
                        subtitle: Text('${item['issue_date'] ?? '—'}'),
                        trailing: Icon(
                          item['return_date'] == null
                              ? LucideIcons.circleCheck
                              : LucideIcons.undo2,
                          color: AppColors.success,
                        ),
                      ),
                    ),
                ],
              ),
            ),
      ],
    );
  }
}
