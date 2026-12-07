import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/date_time_format.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/widgets/employee_photo.dart';
import '../../core/widgets/finance_summary.dart';
import '../../core/widgets/material_month_selector.dart';
import '../auth/data/auth_repository.dart';
import 'admin_form.dart';
import 'admin_resources.dart';
import 'boss_object_finance_screen.dart';
import 'boss_resources.dart';
import 'management_repository.dart';
import 'object_team_list.dart';
import 'object_files_tab.dart';
import 'object_work_progress_tab.dart';

/// A full object page. Financial information is requested only for a boss.
class ObjectDetailsScreen extends ConsumerStatefulWidget {
  const ObjectDetailsScreen({
    required this.workObject,
    required this.canManage,
    super.key,
  });
  final Map<String, dynamic> workObject;
  final bool canManage;
  @override
  ConsumerState<ObjectDetailsScreen> createState() =>
      _ObjectDetailsScreenState();
}

class _ObjectDetailsScreenState extends ConsumerState<ObjectDetailsScreen> {
  int _tab = 0;
  late DateTime _month;
  bool _busy = false;
  String? _error;
  String get _id => '${widget.workObject['id']}';
  String get _detailPath => '/admin/catalog/objects/$_id';
  @override
  void initState() {
    super.initState();
    _month = DateTime(DateTime.now().year, DateTime.now().month);
  }

  void _refresh() {
    ref.invalidate(managementRecordProvider(_detailPath));
    ref.invalidate(managementListProvider('/boss/objects'));
    ref.invalidate(managementPageProvider);
  }

  Future<void> _edit(Map<String, dynamic> item) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminForm(
          title: 'Изменить: Объекты',
          fields: bossResources['/boss/objects']!.editFields!,
          endpoint: '/boss/objects/$_id',
          method: 'PATCH',
          initial: item,
        ),
      ),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _archive() async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Архивировать объект?'),
        content: const AppText(
          'Объект будет убран из действующих списков. История сохранится.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const AppText('Архивировать'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).dio.delete('/boss/objects/$_id');
      if (!mounted) return;
      _refresh();
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = adminError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(managementRecordProvider(_detailPath));
    final loaded = detail.asData?.value['item'];
    final item = {
      ...widget.workObject,
      if (loaded is Map) ...Map<String, dynamic>.from(loaded),
    };
    final name = '${item['name'] ?? tr(context, 'Объект')}';
    final city = '${item['city_name'] ?? ''}';
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        backgroundColor: AppColors.executiveHeader,
        foregroundColor: Colors.white,
        title: Text(
          city.isEmpty ? name : '$city — $name',
          maxLines: 2,
          style: theme.textTheme.titleMedium?.copyWith(color: Colors.white),
        ),
        actions: [
          if (widget.canManage) ...[
            IconButton(
              key: const Key('object_detail_edit'),
              tooltip: tr(context, 'Изменить'),
              onPressed: _busy ? null : () => _edit(item),
              icon: const Icon(LucideIcons.pencil, size: 20),
            ),
            IconButton(
              key: const Key('object_detail_archive'),
              tooltip: tr(context, 'Архивировать'),
              onPressed: _busy ? null : _archive,
              icon: const Icon(LucideIcons.archive, size: 20),
            ),
          ],
        ],
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kTextTabBarHeight),
          child: _ObjectTabs(
            selected: _tab,
            financial: widget.canManage,
            onSelected: (value) => setState(() => _tab = value),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (detail.isLoading) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            Expanded(
              child: switch (_tab) {
                4 => ObjectWorkProgressTab(
                  objectId: _id,
                  canComplete: widget.canManage,
                  onChanged: _refresh,
                ),
                3 => ObjectFilesTab(objectId: _id),
                1 => _ObjectExpenses(
                  id: _id,
                  month: _month,
                  onMonth: (value) => setState(() => _month = value),
                ),
                2 => _ObjectWorkers(id: _id, boss: widget.canManage),
                _ => ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    if (detail.hasError)
                      TextButton.icon(
                        onPressed: _refresh,
                        icon: const Icon(LucideIcons.refreshCw, size: 18),
                        label: const AppText(
                          'Не удалось обновить данные. Повторить',
                        ),
                      ),
                    _ObjectCover(item: item),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        Chip(
                          label: AppText(
                            adminValue(item['status'] ?? 'PLANNED'),
                          ),
                          backgroundColor: item['status'] == 'ACTIVE'
                              ? AppColors.successContainer
                              : theme.colorScheme.surfaceContainerHigh,
                        ),
                        if (item['latitude'] == null ||
                            item['longitude'] == null)
                          const Chip(label: AppText('Координаты не заданы')),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _ObjectAbout(item: item),
                    if (widget.canManage) ...[
                      const SizedBox(height: AppSpacing.lg),
                      _ObjectMonthlyFinance(
                        item: item,
                        month: _month,
                        onMonth: (value) => setState(() => _month = value),
                      ),
                    ],
                  ],
                ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ObjectTabs extends StatelessWidget {
  const _ObjectTabs({
    required this.selected,
    required this.financial,
    required this.onSelected,
  });
  final int selected;
  final bool financial;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) {
    final indices = [0, 4, if (financial) 1, 2, if (financial) 3];
    final theme = Theme.of(context);
    return DefaultTabController(
      key: ValueKey(financial),
      length: indices.length,
      initialIndex: indices.indexOf(selected),
      child: Material(
        color: AppColors.executiveHeader,
        child: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          onTap: (index) => onSelected(indices[index]),
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
          indicatorColor: Colors.white,
          indicatorSize: TabBarIndicatorSize.label,
          dividerColor: Colors.transparent,
          tabs: [
            for (final index in indices)
              Tab(
                key: ValueKey('object_detail_tab_$index'),
                child: AppText(
                  [
                    'Общее',
                    'Расходы',
                    'Сотрудники',
                    'Файлы',
                    'Ход работ',
                  ][index],
                  maxLines: 1,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ObjectCover extends StatelessWidget {
  const _ObjectCover({required this.item});
  final Map<String, dynamic> item;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppRadius.lg),
    child: Stack(
      children: [
        AspectRatio(
          aspectRatio: AppSizes.objectPhotoAspectRatio,
          child: EmployeePhoto(
            url: item['photo_url'] as String?,
            fallback: ColoredBox(
              color: AppColors.operations,
              child: Icon(
                LucideIcons.building2,
                size: 48,
                color: AppColors.operationsInk,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ObjectAbout extends StatelessWidget {
  const _ObjectAbout({required this.item});
  final Map<String, dynamic> item;
  @override
  Widget build(BuildContext context) {
    String date(String key) => item[key] == null
        ? tr(context, 'Не указано')
        : formatDateTimeValue('${item[key]}', dateOnly: true);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(
              'Об объекте',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            for (final entry in <String, String>{
              'Город': '${item['city_name'] ?? tr(context, 'Не указано')}',
              'Адрес': '${item['address'] ?? tr(context, 'Не указано')}',
              if (item['planned_hours'] != null)
                'План, часов': '${item['planned_hours']}',
              if (item['planned_volume_m3'] != null)
                'План, м³': '${item['planned_volume_m3']}',
              'Дата начала': date('start_date'),
              'Плановая дата завершения': date('estimated_end_date'),
              'Ответственный мастер':
                  '${item['responsible_master_name'] ?? tr(context, 'Не назначен')}',
            }.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: AppText(
                        entry.key,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      flex: 3,
                      child: Text(
                        entry.value,
                        style: Theme.of(context).textTheme.bodyMedium,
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

String _objectPeriodPath(String path, DateTime month) => Uri(
  path: path,
  queryParameters: {
    'date_from': DateTime(
      month.year,
      month.month,
    ).toIso8601String().substring(0, 10),
    'date_to': DateTime(
      month.year,
      month.month + 1,
      0,
    ).toIso8601String().substring(0, 10),
  },
).toString();

class _ObjectMonthlyFinance extends ConsumerWidget {
  const _ObjectMonthlyFinance({
    required this.item,
    required this.month,
    required this.onMonth,
  });
  final Map<String, dynamic> item;
  final DateTime month;
  final ValueChanged<DateTime> onMonth;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = _objectPeriodPath('/boss/finance/object/${item['id']}', month);
    final totals = ref.watch(managementListProvider(path));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(
          'Финансы за месяц',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        MaterialMonthSelector(
          value: month,
          onChanged: onMonth,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        ),
        totals.when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => _ObjectRetry(
            error: error,
            onRetry: () => ref.invalidate(managementListProvider(path)),
          ),
          data: (rows) => rows.isEmpty
              ? const AppText(
                  'Подтверждённых операций за выбранный период нет.',
                )
              : Column(
                  children: [
                    for (final row in rows) _ObjectFinanceOverview(row: row),
                  ],
                ),
        ),
        TextButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => BossObjectFinanceScreen(
                workObject: item,
                initialMonth: month,
              ),
            ),
          ),
          icon: const Icon(LucideIcons.chartNoAxesCombined, size: 18),
          label: const AppText('Подробный отчёт'),
        ),
      ],
    );
  }
}

class _ObjectExpenses extends ConsumerWidget {
  const _ObjectExpenses({
    required this.id,
    required this.month,
    required this.onMonth,
  });
  final String id;
  final DateTime month;
  final ValueChanged<DateTime> onMonth;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = _objectPeriodPath(
      '/boss/finance/object/$id/operations',
      month,
    );
    final operations = ref.watch(managementListProvider(path));
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        MaterialMonthSelector(
          value: month,
          onChanged: onMonth,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        ),
        const AppText('Подтверждённые расходы'),
        const SizedBox(height: AppSpacing.md),
        operations.when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => _ObjectRetry(
            error: error,
            onRetry: () => ref.invalidate(managementListProvider(path)),
          ),
          data: (rows) {
            final expenses = rows
                .where((row) => row['kind'] == 'expense')
                .toList();
            if (expenses.isEmpty) {
              return const AppText('Расходов за выбранный месяц нет.');
            }
            return Column(
              children: [
                for (final row in expenses)
                  Card(
                    child: ListTile(
                      title: AppText(adminValue(row['category'])),
                      subtitle: Text(
                        [
                          formatDateTimeValue('${row['date']}', dateOnly: true),
                          if (row['comment'] != null) '${row['comment']}',
                        ].join(' · '),
                      ),
                      trailing: Text(
                        financeAmount(row['amount'], '${row['currency']}'),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ObjectWorkers extends ConsumerWidget {
  const _ObjectWorkers({required this.id, required this.boss});
  final String id;
  final bool boss;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = boss ? '/boss/workers' : '/admin/workers';
    final workers = ref.watch(managementListProvider(path));
    return workers.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ObjectRetry(
        error: error,
        onRetry: () => ref.invalidate(managementListProvider(path)),
      ),
      data: (rows) {
        final assigned = rows
            .where(
              (row) =>
                  row['assignment'] is Map &&
                  '${(row['assignment'] as Map)['object_id']}' == id,
            )
            .toList();
        return ObjectTeamList(workers: assigned);
      },
    );
  }
}

class _ObjectRetry extends StatelessWidget {
  const _ObjectRetry({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Column(
      children: [
        Text(adminError(error)),
        TextButton(onPressed: onRetry, child: const AppText('Повторить')),
      ],
    ),
  );
}

class _ObjectFinanceOverview extends StatelessWidget {
  const _ObjectFinanceOverview({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = '${row['currency']}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns =
                constraints.maxWidth >= 350 &&
                    MediaQuery.textScalerOf(context).scale(14) <= 20
                ? 3
                : 1;
            final width =
                (constraints.maxWidth - AppSpacing.sm * (columns - 1)) /
                columns;
            return Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final metric in [
                  (
                    'Доходы',
                    'approved_revenue',
                    LucideIcons.arrowDownLeft,
                    theme.colorScheme.primary,
                  ),
                  (
                    'Расходы',
                    'approved_expenses',
                    LucideIcons.arrowUpRight,
                    theme.colorScheme.error,
                  ),
                  (
                    'Прибыль',
                    'net_profit',
                    LucideIcons.chartNoAxesCombined,
                    theme.colorScheme.tertiary,
                  ),
                ])
                  Container(
                    width: width,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(metric.$3, size: 20, color: metric.$4),
                        const SizedBox(height: AppSpacing.sm),
                        AppText(metric.$1, style: theme.textTheme.bodySmall),
                        const SizedBox(height: AppSpacing.sm),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            financeAmount(row[metric.$2], currency),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        AppText(
          'Доходы минус расходы. Только подтверждённые операции.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppText(
          'Зарплатные начисления не включаются в расходы автоматически.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }
}
