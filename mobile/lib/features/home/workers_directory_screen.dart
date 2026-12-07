import '../../core/widgets/material_select_field.dart';
import '../../core/widgets/record_card.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/design_tokens.dart';
import 'management_repository.dart';
import '../../core/widgets/employee_photo.dart';
import 'worker_details_screen.dart';
import 'admin_form.dart';
import 'admin_resources.dart';

class WorkersDirectoryScreen extends ConsumerStatefulWidget {
  const WorkersDirectoryScreen({this.manage = false, super.key});
  final bool manage;

  @override
  ConsumerState<WorkersDirectoryScreen> createState() =>
      _WorkersDirectoryScreenState();
}

class _WorkersDirectoryScreenState
    extends ConsumerState<WorkersDirectoryScreen> {
  final _search = TextEditingController();
  int _tab = 0;
  bool _filterDrawerOpen = false;
  final _filters = List.generate(3, (_) => <String, String>{});
  Map<String, String> get _currentFilters => _filters[_tab];
  String? get _city => _currentFilters['city'];
  String get _path => widget.manage ? '/admin/workers' : '/boss/workers';

  Future<void> _create() async {
    final resource = adminResources['/admin/workers']!;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminForm(
          title: 'Добавить сотрудника',
          endpoint: resource.path,
          fields: resource.fields,
        ),
      ),
    );
    if (saved == true && mounted) await _refresh();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(managementListProvider(_path));
    try {
      await ref.read(managementListProvider(_path).future);
    } catch (_) {}
  }

  void _reset() => setState(() {
    _search.clear();
    _currentFilters.clear();
  });

  Future<void> _openFilters(List<Map<String, dynamic>> items) async {
    if (_filterDrawerOpen) return;
    _filterDrawerOpen = true;
    final tab = _tab;
    try {
      await showGeneralDialog<void>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: true,
        barrierLabel: tr(context, 'Закрыть'),
        transitionDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
        pageBuilder: (_, _, _) => Align(
          alignment: AlignmentDirectional.centerEnd,
          child: _WorkerFiltersDrawer(
            tab: tab,
            items: items,
            initial: _filters[tab],
            onApply: (filters) {
              if (mounted) setState(() => _filters[tab] = filters);
            },
          ),
        ),
        transitionBuilder: (_, animation, _, child) => SlideTransition(
          position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
              .animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
          child: child,
        ),
      );
    } finally {
      _filterDrawerOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(managementListProvider(_path));
    return Scaffold(
      backgroundColor: AppColors.surface,
      floatingActionButton: widget.manage
          ? FloatingActionButton.extended(
              heroTag: this,
              key: const Key('admin_create_worker'),
              onPressed: _create,
              icon: const Icon(LucideIcons.plus),
              label: const AppText('Добавить'),
            )
          : null,
      body: Column(
        children: [
          DefaultTabController(
            length: 3,
            child: Material(
              color: AppColors.executiveHeader,
              child: TabBar(
                onTap: (value) => setState(() => _tab = value),
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                indicatorColor: Colors.white,
                indicatorSize: TabBarIndicatorSize.label,
                dividerColor: Colors.transparent,
                labelStyle: Theme.of(context).textTheme.labelLarge,
                tabs: const [
                  Tab(key: Key('workers_tab_0'), child: AppText('Все')),
                  Tab(
                    key: Key('workers_tab_1'),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AppText('По объектам'),
                    ),
                  ),
                  Tab(
                    key: Key('workers_tab_2'),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AppText('По бригадам'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: result.when(
              loading: () => ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Semantics(
                    label: tr(context, 'Қызметкерлер жүктелуде'),
                    child: const _DirectorySkeleton(),
                  ),
                ],
              ),
              error: (_, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.cloudOff,
                        size: 32,
                        color: AppColors.onSurfaceVariant,
                      ),
                      const SizedBox(height: 16),
                      const AppText(
                        'Қызметкерлерді жүктеу мүмкін болмады',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: () =>
                            ref.invalidate(managementListProvider(_path)),
                        icon: const Icon(LucideIcons.refreshCw),
                        label: const AppText('Қайталау'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (items) {
                final cities =
                    items
                        .map((item) => _text(item['city']))
                        .where((city) => city.isNotEmpty)
                        .toSet()
                        .toList()
                      ..sort();
                final query = _search.text.trim().toLowerCase();
                final filtered = items
                    .where(
                      (item) =>
                          (_city == null || _text(item['city']) == _city) &&
                          _currentFilters.entries.every(
                            (filter) =>
                                _workerField(item, filter.key) ==
                                (filter.value == '__none__'
                                    ? ''
                                    : filter.value),
                          ) &&
                          [
                            'full_name',
                            'employee_id',
                            'city',
                            'brigade_name',
                            'object_name',
                          ].any(
                            (key) => _workerField(
                              item,
                              key,
                            ).toLowerCase().contains(query),
                          ),
                    )
                    .toList();
                final rows = <Widget>[];
                if (_tab == 0) {
                  rows.addAll(
                    filtered.map(
                      (item) => _WorkerRow(worker: item, manage: widget.manage),
                    ),
                  );
                } else {
                  final field = _tab == 1 ? 'object_name' : 'brigade_name';
                  final groups = <String, List<Map<String, dynamic>>>{};
                  for (final item in filtered) {
                    final name = _workerField(item, field);
                    final label = name.isEmpty
                        ? (_tab == 1 ? 'Без объекта' : 'Без бригады')
                        : name;
                    groups.putIfAbsent(label, () => []).add(item);
                  }
                  for (final name in groups.keys.toList()..sort()) {
                    rows.add(
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.md,
                        ),
                        child: AppText(
                          '$name · ${groups[name]!.length}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    );
                    rows.addAll(
                      groups[name]!.map(
                        (item) =>
                            _WorkerRow(worker: item, manage: widget.manage),
                      ),
                    );
                  }
                }
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final horizontal = constraints.maxWidth > 720
                        ? (constraints.maxWidth - 680) / 2
                        : 16.0;
                    return RefreshIndicator(
                      onRefresh: _refresh,
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              horizontal,
                              20,
                              horizontal,
                              0,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      const Expanded(
                                        child: AppText(
                                          'Команда',
                                          style: TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -1,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: tr(context, 'Тізімді жаңарту'),
                                        onPressed: () => ref.invalidate(
                                          managementListProvider(_path),
                                        ),
                                        icon: const Icon(
                                          LucideIcons.refreshCw,
                                          size: 21,
                                        ),
                                      ),
                                    ],
                                  ),
                                  AppText(
                                    '${items.length} қызметкер · ${cities.length} қала',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  _TeamStatistics(items: items, cities: cities),
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _search,
                                          onChanged: (_) => setState(() {}),
                                          style: const TextStyle(fontSize: 16),
                                          decoration: InputDecoration(
                                            hintText: 'Қызметкерді іздеу',
                                            prefixIcon: const Icon(
                                              LucideIcons.search,
                                              size: 20,
                                            ),
                                            suffixIcon: query.isEmpty
                                                ? null
                                                : IconButton(
                                                    tooltip: tr(
                                                      context,
                                                      'Іздеуді тазалау',
                                                    ),
                                                    onPressed: () =>
                                                        setState(_search.clear),
                                                    icon: const Icon(
                                                      LucideIcons.x,
                                                      size: 18,
                                                    ),
                                                  ),
                                            filled: true,

                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 12,
                                                ),
                                          ).localized(context),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      IconButton.filledTonal(
                                        key: const Key('workers_filters'),
                                        tooltip: tr(context, 'Фильтры'),
                                        onPressed: () => _openFilters(items),
                                        icon: Badge(
                                          isLabelVisible:
                                              _currentFilters.isNotEmpty,
                                          child: const Icon(
                                            LucideIcons.slidersHorizontal,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: AppText(
                                          'Тізім · ${filtered.length}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppColors.onSurfaceVariant,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      if (query.isNotEmpty ||
                                          _currentFilters.isNotEmpty)
                                        TextButton(
                                          onPressed: _reset,
                                          child: const AppText(
                                            'Сүзгіні тазалау',
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                ],
                              ),
                            ),
                          ),
                          if (filtered.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: Padding(
                                padding: const EdgeInsets.all(32),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      LucideIcons.users,
                                      size: 36,
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                    const SizedBox(height: 16),
                                    AppText(
                                      items.isEmpty
                                          ? 'Әзірге қызметкерлер жоқ'
                                          : 'Қызметкер табылмады',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    if (items.isNotEmpty)
                                      AppText(
                                        'Іздеу сөзін немесе қала сүзгісін өзгертіңіз.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            )
                          else
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                horizontal,
                                0,
                                horizontal,
                                24,
                              ),
                              sliver: SliverList.builder(
                                itemCount: rows.length,
                                itemBuilder: (_, index) => rows[index],
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamStatistics extends StatelessWidget {
  const _TeamStatistics({required this.items, required this.cities});
  final List<Map<String, dynamic>> items;
  final List<String> cities;

  @override
  Widget build(BuildContext context) {
    final active = items.where((item) => item['status'] == 'ACTIVE').length;
    final unassigned = items
        .where((item) => _text(item['brigade_name']).isEmpty)
        .length;
    final metrics = [
      ('Активны', '$active'),
      ('Без бригады', '$unassigned'),
      ('Города', '${cities.length}'),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
        final stacked =
            constraints.maxWidth / metrics.length <
            AppSizes.summaryCellWidth * scale;
        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: stacked
              ? Column(
                  children: [
                    for (var index = 0; index < metrics.length; index++) ...[
                      if (index > 0) const Divider(),
                      _TeamMetric(
                        label: metrics[index].$1,
                        value: metrics[index].$2,
                        horizontal: true,
                      ),
                    ],
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    for (var index = 0; index < metrics.length; index++) ...[
                      if (index > 0)
                        Container(
                          width: 1,
                          height: AppSpacing.xxl,
                          margin: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      Expanded(
                        child: _TeamMetric(
                          label: metrics[index].$1,
                          value: metrics[index].$2,
                        ),
                      ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

class _TeamMetric extends StatelessWidget {
  const _TeamMetric({
    required this.label,
    required this.value,
    this.horizontal = false,
  });

  final String label;
  final String value;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final valueText = Text(
      value,
      style: text.headlineSmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final labelText = AppText(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: text.labelMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w500,
      ),
    );

    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: horizontal
            ? Row(
                children: [
                  Expanded(child: labelText),
                  const SizedBox(width: AppSpacing.md),
                  valueText,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  valueText,
                  const SizedBox(height: AppSpacing.xs),
                  labelText,
                ],
              ),
      ),
    );
  }
}

String _text(Object? value) => value?.toString().trim() ?? '';

String _cityName(String city) =>
    const {
      'Kursk': 'Курск',
      'Lipetsk': 'Липецк',
      'Voronezh': 'Воронеж',
    }[city] ??
    city;

class _WorkerRow extends ConsumerWidget {
  const _WorkerRow({required this.worker, required this.manage});
  final Map<String, dynamic> worker;
  final bool manage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = _text(worker['full_name']);
    final initials = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first)
        .join()
        .toUpperCase();
    final role =
        const {
          'WORKER': 'Қызметкер',
          'MASTER': 'Шебер',
          'ADMIN': 'Әкімші',
          'BOSS': 'Басшы',
        }[_text(worker['role'])] ??
        'Қызметкер';
    final city = _text(worker['city']);
    final cityLabel = city.isEmpty ? 'Қала көрсетілмеген' : _cityName(city);
    final brigade = _text(worker['brigade_name']);
    final status = _text(worker['work_status'] ?? worker['status']);
    final statusLabel =
        const {
          'VACATION': 'Отпуск',
          'SICK_LEAVE': 'Больничный',
          'DAY_OFF': 'Выходной',
          'ACTIVE': 'Активен',
          'BLOCKED': 'Заблокирован',
          'ARCHIVED': 'В архиве',
        }[status] ??
        status;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RecordCard(
          status: statusLabel,
          leading: _WorkerAvatar(
            id: '${worker['id']}',
            photoUrl: worker['photo_url'] as String?,
            initials: initials,
            role: _text(worker['role']),
          ),
          title: AppText(
            name.isEmpty ? 'Аты көрсетілмеген' : name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: AppText(
              [role, cityLabel, if (brigade.isNotEmpty) brigade].join(' · '),
            ),
          ),
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => WorkerDetailsScreen(
                worker: worker,
                canEdit: manage,
                onEdit: !manage
                    ? null
                    : () async {
                        final resource = adminResources['/admin/workers']!;
                        final path = '/admin/catalog/workers/${worker['id']}';
                        ref.invalidate(managementRecordProvider(path));
                        final record = await ref.read(
                          managementRecordProvider(path).future,
                        );
                        if (!context.mounted) return null;
                        final initial = {
                          ...worker,
                          if (record['item'] is Map)
                            ...Map<String, dynamic>.from(record['item'] as Map),
                        };
                        final saved = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) => AdminForm(
                              title: 'Изменить сотрудника',
                              fields: resource.editFields!,
                              endpoint: '/admin/workers/${worker['id']}',
                              method: 'PATCH',
                              initial: initial,
                            ),
                          ),
                        );
                        if (saved != true) return null;
                        ref.invalidate(managementListProvider);
                        ref.invalidate(managementPageProvider);
                        ref.invalidate(managementRecordProvider(path));
                        final updated = await ref.read(
                          managementRecordProvider(path).future,
                        );
                        return {
                          ...worker,
                          ...Map<String, dynamic>.from(updated['item'] as Map),
                        };
                      },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WorkerAvatar extends StatelessWidget {
  const _WorkerAvatar({
    required this.id,
    required this.photoUrl,
    required this.initials,
    required this.role,
  });

  final String id;
  final String? photoUrl;
  final String initials;
  final String role;

  @override
  Widget build(BuildContext context) {
    final badgeLabel = switch (role) {
      'WORKER' => 'Р',
      'MASTER' => 'М',
      _ => null,
    };
    final badgeColor = role == 'MASTER' ? AppColors.success : AppColors.primary;
    final roleLabel = role == 'MASTER' ? 'Мастер' : 'Работник';

    return SizedBox.square(
      key: Key('worker_avatar_$id'),
      dimension: AppSizes.employeeAvatar,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipOval(
              child: ColoredBox(
                color: AppColors.surfaceContainerHigh,
                child: EmployeePhoto(
                  url: photoUrl,
                  fallback: Center(
                    child: AppText(
                      initials.isEmpty ? '—' : initials,
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (badgeLabel != null)
            PositionedDirectional(
              end: -2,
              bottom: -2,
              child: Semantics(
                label: 'Роль: $roleLabel',
                child: Container(
                  key: Key('worker_role_badge_$id'),
                  width: AppSizes.employeeRoleBadge,
                  height: AppSizes.employeeRoleBadge,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.shadow.withValues(alpha: .18),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ExcludeSemantics(
                    child: AppText(
                      badgeLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DirectorySkeleton extends StatelessWidget {
  const _DirectorySkeleton();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      const SizedBox(height: 20),
      ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: ColoredBox(
          color: AppColors.surfaceContainerLow,
          child: Column(
            children: [
              for (var index = 0; index < 5; index++) ...[
                const SizedBox(height: 96),
                if (index != 4)
                  const Divider(height: 1, indent: 76, thickness: .5),
              ],
            ],
          ),
        ),
      ),
    ],
  );
}

String _workerField(Map<String, dynamic> item, String field) {
  final assignment = item['assignment'];
  return _text(item[field] ?? (assignment is Map ? assignment[field] : null));
}

class _WorkerFiltersDrawer extends StatefulWidget {
  const _WorkerFiltersDrawer({
    required this.tab,
    required this.items,
    required this.initial,
    required this.onApply,
  });
  final int tab;
  final List<Map<String, dynamic>> items;
  final Map<String, String> initial;
  final ValueChanged<Map<String, String>> onApply;
  @override
  State<_WorkerFiltersDrawer> createState() => _WorkerFiltersDrawerState();
}

class _WorkerFiltersDrawerState extends State<_WorkerFiltersDrawer> {
  late Map<String, String> _draft;
  @override
  void initState() {
    super.initState();
    _draft = Map.of(widget.initial);
  }

  @override
  void didUpdateWidget(covariant _WorkerFiltersDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initial != widget.initial) _draft = Map.of(widget.initial);
  }

  @override
  Widget build(BuildContext context) {
    final fields = <String, String>{
      'city': 'Город',
      if (widget.tab == 1) 'object_name': 'Объект',
      if (widget.tab == 2) 'brigade_name': 'Бригада',
      'status': 'Статус',
      if (widget.tab != 1) 'object_name': 'Объект',
      if (widget.tab != 2) 'brigade_name': 'Бригада',
    };
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            ListTile(
              title: const AppText('Фильтры'),
              subtitle: AppText(
                ['Все', 'По объектам', 'По бригадам'][widget.tab],
              ),
              trailing: IconButton(
                tooltip: tr(context, 'Закрыть'),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(LucideIcons.x),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  for (final field in fields.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: MaterialSelectField<String>(
                        key: ValueKey('${field.key}:${_draft[field.key]}'),
                        initialValue: _draft[field.key] ?? '',
                        decoration: InputDecoration(
                          labelText: tr(context, field.value),
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: AppText('Все'),
                          ),
                          for (final value
                              in (widget.items
                                  .map((item) => _workerField(item, field.key))
                                  .toSet()
                                  .toList()
                                ..sort()))
                            DropdownMenuItem(
                              value: value.isEmpty ? '__none__' : value,
                              child: AppText(
                                value.isEmpty
                                    ? 'Не указано'
                                    : field.key == 'city'
                                    ? _cityName(value)
                                    : field.key == 'status'
                                    ? ({
                                            'ACTIVE': 'Активен',
                                            'BLOCKED': 'Заблокирован',
                                            'ARCHIVED': 'В архиве',
                                          }[value] ??
                                          value)
                                    : value,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) => setState(() {
                          if (value == null || value.isEmpty) {
                            _draft.remove(field.key);
                          } else {
                            _draft[field.key] = value;
                          }
                        }),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextButton(
                    onPressed: () => setState(_draft.clear),
                    child: const AppText('Сбросить'),
                  ),
                  FilledButton(
                    key: const Key('workers_filters_apply'),
                    onPressed: () {
                      widget.onApply(Map.of(_draft));
                      Navigator.pop(context);
                    },
                    child: const AppText('Применить'),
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
