import '../../core/widgets/employee_photo.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/date_time_format.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/widgets/finance_summary.dart';
import '../../core/widgets/material_select_field.dart';
import '../auth/application/auth_controller.dart';
import '../security/security_screen.dart';
import '../push/notification_inbox_screen.dart';
import 'object_details_screen.dart';
import 'management_repository.dart';
import 'operational_dashboard.dart';

/// The compact identity masthead used only on the executive overview.
class BossHomeHeader extends ConsumerWidget {
  const BossHomeHeader({
    this.onOpenMenu,
    required this.onOpenApprovals,
    this.roleLabel = 'Руководитель',
    super.key,
  });
  final VoidCallback? onOpenMenu;
  final VoidCallback onOpenApprovals;
  final String roleLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final name = user?.fullName?.trim();
    final displayName = name != null && name.isNotEmpty
        ? name
        : user?.phone ?? tr(context, 'Профиль');
    final initials = name != null && name.isNotEmpty
        ? name
              .split(RegExp(r'\s+'))
              .take(2)
              .map((part) => part.substring(0, 1))
              .join()
              .toUpperCase()
        : null;
    final theme = Theme.of(context);
    return Material(
      color: AppColors.executiveHeader,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.lg,
        ),
        child: Row(
          children: [
            if (onOpenMenu != null)
              IconButton(
                key: const Key('panel_open_drawer'),
                tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
                onPressed: onOpenMenu,
                icon: const Icon(
                  LucideIcons.menu,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            Expanded(
              child: InkWell(
                key: const Key('overview_open_profile'),
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () => openSecurity(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: AppSpacing.lg,
                        backgroundColor: AppColors.operations,
                        foregroundColor: AppColors.operationsInk,
                        child: initials == null
                            ? const Icon(LucideIcons.userRound)
                            : Text(
                                initials,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: AppColors.operationsInk,
                                ),
                              ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText(
                              'Здравствуйте,',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white70,
                              ),
                            ),
                            Text(
                              displayName,
                              key: const Key('overview_user_name'),
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: Colors.white,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            AppText(
                              roleLabel,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              key: const Key('panel_notifications'),
              tooltip: tr(context, 'Уведомления'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      NotificationInboxScreen(onOpenApprovals: onOpenApprovals),
                ),
              ),
              icon: const Icon(LucideIcons.bell, color: Colors.white, size: 23),
            ),
          ],
        ),
      ),
    );
  }
}

class BossHomeOverview extends ConsumerStatefulWidget {
  const BossHomeOverview({required this.onOpen, super.key});
  final ValueChanged<String> onOpen;
  @override
  ConsumerState<BossHomeOverview> createState() => _BossHomeOverviewState();
}

class _BossHomeOverviewState extends ConsumerState<BossHomeOverview> {
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted &&
          TickerMode.valuesOf(context).enabled &&
          ModalRoute.of(context)?.isCurrent == true &&
          (WidgetsBinding.instance.lifecycleState == null ||
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed) &&
          !ref
              .read(managementRecordProvider('/boss/dashboard?days=30'))
              .isLoading) {
        ref.invalidate(managementRecordProvider('/boss/dashboard?days=30'));
      }
    });
  }

  String? _objectId;
  String _stage = 'ACTIVE';
  final _detailsController = ExpansibleController();
  final _detailsKey = GlobalKey();

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _detailsController.dispose();
    super.dispose();
  }

  void _openDetails() {
    _detailsController.expand();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _detailsKey.currentContext != null) {
        Scrollable.ensureVisible(
          _detailsKey.currentContext!,
          duration: const Duration(milliseconds: 250),
        );
      }
    });
  }

  static const _stages = [
    ('ACTIVE', 'В работе'),
    ('PLANNED', 'План'),
    ('PAUSED', 'Пауза'),
    ('COMPLETED', 'Завершены'),
  ];

  Future<void> _refresh() async {
    ref.invalidate(managementRecordProvider('/boss/dashboard?days=30'));
    for (final path in [
      '/boss/workers',
      '/boss/objects',
      '/boss/pending-approvals',
      '/boss/finance',
    ]) {
      ref.invalidate(managementListProvider(path));
    }
    await Future.wait([
      ref
          .read(managementRecordProvider('/boss/dashboard?days=30').future)
          .then<void>((_) {}, onError: (_, _) {}),
      ref
          .read(managementListProvider('/boss/objects').future)
          .then<void>((_) {}, onError: (_, _) {}),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final workers = ref.watch(managementListProvider('/boss/workers'));
    final objects = ref.watch(managementListProvider('/boss/objects'));
    final approvals = ref.watch(
      managementListProvider('/boss/pending-approvals'),
    );
    final finance = ref.watch(managementListProvider('/boss/finance'));
    final report = ref.watch(
      managementRecordProvider('/boss/dashboard?days=30'),
    );
    final rows = objects.asData?.value ?? const <Map<String, dynamic>>[];
    final selectedId = rows.any((row) => '${row['id']}' == _objectId)
        ? _objectId
        : null;
    final scoped = rows
        .where((row) => selectedId == null || '${row['id']}' == selectedId)
        .toList();
    final visible = scoped
        .where((row) => '${row['status'] ?? 'ACTIVE'}'.toUpperCase() == _stage)
        .toList();
    final today = report.asData?.value['today'] as Map<String, dynamic>?;
    final reportDate = report.asData?.value['date_to'];
    String count(AsyncValue<List<Map<String, dynamic>>> source) =>
        source.isLoading
        ? '…'
        : source.hasError
        ? '—'
        : '${source.value?.length ?? 0}';
    final metrics = <Widget>[
      _HomeMetric(
        label: 'Сотрудники',
        value: count(workers),
        icon: LucideIcons.users,
        tint: AppColors.operations,
        ink: AppColors.primary,
        onTap: () => widget.onOpen('/boss/workers'),
      ),
      _HomeMetric(
        label: 'Объекты',
        value: count(objects),
        icon: LucideIcons.building2,
        tint: AppColors.successContainer,
        ink: AppColors.success,
        onTap: () => widget.onOpen('/boss/objects'),
      ),
      _HomeMetric(
        label: 'На смене',
        value: report.isLoading
            ? '…'
            : today?['working'] == null
            ? '—'
            : '${today!['working']}',
        icon: LucideIcons.circleCheck,
        tint: AppColors.successContainer,
        ink: AppColors.success,
        subtitle: reportDate == null
            ? null
            : '${formatDateTimeValue(reportDate, dateOnly: true)} · МСК',
        onTap: _openDetails,
      ),
      _HomeMetric(
        label: 'Ждут решения',
        value: count(approvals),
        icon: LucideIcons.clipboardCheck,
        tint: Theme.of(context).colorScheme.errorContainer,
        ink: Theme.of(context).colorScheme.error,
        onTap: () => widget.onOpen('/boss/pending-approvals'),
      ),
    ];
    final projectSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: AppText(
                'Текущие объекты',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: tr(context, 'Все объекты'),
              onPressed: () => widget.onOpen('/boss/objects'),
              icon: const Icon(LucideIcons.arrowUpRight),
            ),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final stage in _stages)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    label: AppText(
                      '${stage.$2} · ${scoped.where((row) => '${row['status'] ?? 'ACTIVE'}'.toUpperCase() == stage.$1).length}',
                    ),
                    selected: _stage == stage.$1,
                    onSelected: (_) => setState(() => _stage = stage.$1),
                    showCheckmark: false,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (objects.isLoading)
          const LinearProgressIndicator()
        else if (objects.hasError)
          _OverviewMessage(
            text: 'Не удалось загрузить объекты',
            onRetry: _refresh,
          )
        else if (visible.isEmpty)
          const _OverviewMessage(text: 'На этом этапе объектов нет')
        else
          for (final item in visible.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _CurrentObjectRow(
                item: item,
                status: _stages.firstWhere((entry) => entry.$1 == _stage).$2,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ObjectDetailsScreen(workObject: item, canManage: true),
                  ),
                ),
              ),
            ),
      ],
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OverviewFilter(
          objects: rows,
          selected: selectedId,
          onChanged: (value) => setState(() {
            _objectId = value;
            if (value != null) {
              final status =
                  '${rows.firstWhere((row) => '${row['id']}' == value)['status'] ?? 'ACTIVE'}'
                      .toUpperCase();
              if (_stages.any((entry) => entry.$1 == status)) _stage = status;
            }
          }),
        ),
        const SizedBox(height: AppSpacing.md),
        AppText(
          'Вся компания',
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 840 ? 4 : 2;
            final width =
                (constraints.maxWidth - (columns - 1) * AppSpacing.sm) /
                columns;
            return Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final metric in metrics)
                  SizedBox(width: width, child: metric),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        LayoutBuilder(
          builder: (context, constraints) {
            final summary = _ObjectCompletion(
              objects: scoped,
              loading: objects.isLoading,
              failed: objects.hasError,
            );
            if (constraints.maxWidth >= 840) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: summary),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(flex: 3, child: projectSection),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                summary,
                const SizedBox(height: AppSpacing.lg),
                projectSection,
              ],
            );
          },
        ),
        if (workers.hasError || approvals.hasError || report.hasError)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: _OverviewMessage(
              text: 'Часть показателей недоступна',
              onRetry: _refresh,
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            key: _detailsKey,
            controller: _detailsController,
            title: const AppText('Смены, люди и результат'),
            leading: const Icon(LucideIcons.chartNoAxesCombined),
            children: [
              OperationalDashboard(
                isBoss: true,
                embedded: true,
                onOpen: widget.onOpen,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Material(
          color: AppColors.finance,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => widget.onOpen('/boss/finance'),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.wallet),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppText(
                          'Чистая прибыль',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      const Icon(LucideIcons.chevronRight, size: 18),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (finance.isLoading)
                    const LinearProgressIndicator()
                  else if (finance.hasError)
                    const AppText('Данные недоступны')
                  else if (finance.requireValue.isEmpty)
                    const AppText('Операций пока нет')
                  else
                    for (final amount in finance.requireValue)
                      FinanceLine(
                        '${amount['currency']}',
                        amount['net_profit'],
                        '${amount['currency']}',
                      ),
                  const SizedBox(height: AppSpacing.xs),
                  AppText(
                    'За всё время · вся компания',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
    return ColoredBox(
      color: AppColors.executiveHeader,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
        child: Material(
          color: AppColors.surfaceContainerLow,
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: MediaQuery.sizeOf(context).width >= 1500
                    ? (MediaQuery.sizeOf(context).width - 1380) / 2
                    : AppSpacing.md,
                vertical: AppSpacing.md,
              ),
              children: [content],
            ),
          ),
        ),
      ),
    );
  }
}

class _OverviewFilter extends StatelessWidget {
  const _OverviewFilter({
    required this.objects,
    required this.selected,
    required this.onChanged,
  });
  final List<Map<String, dynamic>> objects;
  final String? selected;
  final ValueChanged<String?> onChanged;
  @override
  Widget build(BuildContext context) {
    final date = formatDateTimeValue(
      DateTime.now().toIso8601String(),
      dateOnly: true,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final field = MaterialSelectField<String>(
          key: const Key('home_object_filter'),
          initialValue: selected ?? '',
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
          ),
          items: [
            DropdownMenuItem(
              value: '',
              child: AppText(
                'Все объекты',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            for (final item in objects)
              DropdownMenuItem(
                value: '${item['id']}',
                child: Text(
                  '${item['name']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) => onChanged(value == '' ? null : value),
        );
        final today = Text(
          '${tr(context, 'Сегодня')}, $date',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.onSurfaceVariant),
        );
        if (constraints.maxWidth < 360 ||
            MediaQuery.textScalerOf(context).scale(16) > 22) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              field,
              const SizedBox(height: AppSpacing.sm),
              today,
            ],
          );
        }
        return Row(
          children: [
            Expanded(flex: 3, child: field),
            const SizedBox(width: AppSpacing.md),
            Expanded(flex: 2, child: today),
          ],
        );
      },
    );
  }
}

class _HomeMetric extends StatelessWidget {
  const _HomeMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    required this.ink,
    required this.onTap,
    this.subtitle,
  });
  final String label, value;
  final String? subtitle;
  final IconData icon;
  final Color tint, ink;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(AppRadius.md),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final iconBox = Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(icon, color: ink, size: 23),
              );
              final text = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    label,
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: AppColors.onSurfaceVariant),
                    ),
                ],
              );
              if (constraints.maxWidth < 155 ||
                  MediaQuery.textScalerOf(context).scale(16) > 22) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    iconBox,
                    const SizedBox(height: AppSpacing.sm),
                    text,
                  ],
                );
              }
              return Row(
                children: [
                  iconBox,
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: text),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _ObjectCompletion extends StatelessWidget {
  const _ObjectCompletion({
    required this.objects,
    required this.loading,
    required this.failed,
  });
  final List<Map<String, dynamic>> objects;
  final bool loading, failed;
  @override
  Widget build(BuildContext context) {
    final total = objects.length;
    final completed = objects
        .where((item) => '${item['status']}'.toUpperCase() == 'COMPLETED')
        .length;
    final fraction = total == 0 ? null : completed / total;
    final number = loading
        ? '…'
        : failed || fraction == null
        ? '—'
        : '${(fraction * 100).round()}%';
    final ring = SizedBox.square(
      dimension: 88,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: loading
                  ? null
                  : failed
                  ? 0
                  : fraction ?? 0,
              color: AppColors.success,
              backgroundColor: AppColors.successContainer,
              strokeWidth: 7,
              strokeCap: StrokeCap.round,
            ),
          ),
          Text(number, style: Theme.of(context).textTheme.titleLarge),
        ],
      ),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          'Завершено объектов',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          loading
              ? '…'
              : failed
              ? '—'
              : '$completed / $total',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.xs),
        AppText(
          'По статусам выбранных объектов',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.onSurfaceVariant),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText('Общая сводка', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.outlineVariant),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 250 ||
                  MediaQuery.textScalerOf(context).scale(16) > 22) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ring,
                    const SizedBox(height: AppSpacing.md),
                    details,
                  ],
                );
              }
              return Row(
                children: [
                  ring,
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(child: details),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CurrentObjectRow extends StatelessWidget {
  const _CurrentObjectRow({
    required this.item,
    required this.status,
    required this.onTap,
  });
  final Map<String, dynamic> item;
  final String status;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(AppRadius.md),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: AppSizes.equipmentThumbnail,
              height: AppSizes.equipmentThumbnail,
              decoration: BoxDecoration(
                color: AppColors.operations,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              clipBehavior: Clip.antiAlias,
              child: EmployeePhoto(
                url: item['photo_url'] as String?,
                fallback: Icon(
                  LucideIcons.building2,
                  color: AppColors.operationsInk,
                  size: 29,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item['name'] ?? tr(context, 'Объект')}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if ('${item['city_name'] ?? item['address'] ?? ''}'
                      .isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${item['city_name'] ?? item['address']}${item['photo_is_demo'] == true ? ' · ${tr(context, 'Демо-фото')}' : ''}',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.onSurfaceVariant),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.successContainer,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: AppText(
                      status,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: AppColors.success),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(LucideIcons.chevronRight, size: 16),
          ],
        ),
      ),
    ),
  );
}

class _OverviewMessage extends StatelessWidget {
  const _OverviewMessage({required this.text, this.onRetry});
  final String text;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(text),
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: const AppText('Повторить')),
      ],
    ),
  );
}
