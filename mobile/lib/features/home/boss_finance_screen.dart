import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/design_tokens.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/widgets/material_month_selector.dart';
import '../../core/widgets/material_select_field.dart';
import '../../core/widgets/material_date_picker.dart';
import '../../core/widgets/finance_summary.dart';
import 'admin_form.dart';
import 'admin_resource_screen.dart';
import 'boss_resources.dart';
import 'boss_objects_screen.dart';
import 'finance_trend.dart';
import 'management_repository.dart';

class BossFinanceScreen extends StatefulWidget {
  const BossFinanceScreen({this.ledger = false, super.key});
  final bool ledger;

  @override
  State<BossFinanceScreen> createState() => _BossFinanceScreenState();
}

class _BossFinanceScreenState extends State<BossFinanceScreen> {
  int _section = 0;
  final Set<int> _visited = {0};

  @override
  Widget build(BuildContext context) {
    if (widget.ledger) return const _FinanceReportScreen(ledger: true);
    return Column(
      children: [
        Material(
          color: AppColors.executiveHeader,
          child: DefaultTabController(
            length: 3,
            child: TabBar(
              onTap: (value) => setState(() {
                _section = value;
                _visited.add(value);
              }),
              labelColor: AppColors.onNavigation,
              unselectedLabelColor: AppColors.navigationMuted,
              indicatorColor: AppColors.onNavigation,
              dividerColor: Colors.transparent,
              tabs: const [
                Tab(key: Key('finance_tab_summary'), child: AppText('Сводка')),
                Tab(key: Key('finance_tab_revenues'), child: AppText('Доходы')),
                Tab(
                  key: Key('finance_tab_expenses'),
                  child: AppText('Расходы'),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _section,
            children: [
              const _FinanceReportScreen(),
              if (_visited.contains(1))
                AdminResourceScreen(
                  key: const Key('finance_revenues'),
                  resource: bossResources['/boss/revenues']!,
                )
              else
                const SizedBox.shrink(),
              if (_visited.contains(2))
                AdminResourceScreen(
                  key: const Key('finance_expenses'),
                  resource: bossResources['/boss/expenses']!,
                )
              else
                const SizedBox.shrink(),
            ],
          ),
        ),
      ],
    );
  }
}

class _FinanceReportScreen extends ConsumerStatefulWidget {
  const _FinanceReportScreen({this.ledger = false});
  final bool ledger;
  @override
  ConsumerState<_FinanceReportScreen> createState() =>
      _FinanceReportScreenState();
}

class _FinanceReportScreenState extends ConsumerState<_FinanceReportScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  String _path = '/boss/finance';
  void _monthChanged(DateTime month) {
    final query = Map<String, String>.of(Uri.parse(_path).queryParameters);
    query['date_from'] = month.toIso8601String().substring(0, 10);
    query['date_to'] = DateTime(
      month.year,
      month.month + 1,
      0,
    ).toIso8601String().substring(0, 10);
    setState(() {
      _month = month;
      _path = Uri(path: '/boss/finance', queryParameters: query).toString();
    });
  }

  Future<void> _filters() async {
    final result = await Navigator.of(context).push<Map<String, String>>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const AppText('Фильтры отчёта')),
          body: _FinanceFilters(query: Uri.parse(_path).queryParameters),
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(
      () => _path = Uri(
        path: '/boss/finance',
        queryParameters: result.isEmpty ? null : result,
      ).toString(),
    );
    final from = DateTime.tryParse(result['date_from'] ?? '');
    if (from != null) _month = DateTime(from.year, from.month);
    ref.invalidate(managementListProvider(_path));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ledger) {
      final period =
          '${_month.year}-${_month.month.toString().padLeft(2, '0')}-01';
      return Column(
        children: [
          MaterialMonthSelector(
            value: _month,
            onChanged: (date) => setState(() => _month = date),
          ),
          Expanded(
            child: AdminResourceScreen(
              key: ValueKey(period),
              resource: bossResources['/boss/ledger']!,
              query: '?period=$period',
            ),
          ),
        ],
      );
    }
    final theme = Theme.of(context);
    final query = Uri.parse(_path).queryParameters;
    final rows = ref.watch(managementListProvider(_path));
    final cities = ref.watch(managementListProvider('/cities'));
    final objects = ref.watch(managementListProvider('/boss/objects'));
    final filtered = query.isNotEmpty;
    String? cityName;
    String? objectName;
    for (final row in cities.asData?.value ?? <Map<String, dynamic>>[]) {
      if ('${row['id']}' == query['city_id']) {
        cityName = _cityLabel('${row['name']}');
      }
    }
    for (final row in objects.asData?.value ?? <Map<String, dynamic>>[]) {
      if ('${row['id']}' == query['object_id']) {
        objectName = '${row['name']}';
      }
    }
    String? scope;
    if (query['object_id'] != null) {
      for (final row in objects.asData?.value ?? <Map<String, dynamic>>[]) {
        if ('${row['id']}' == query['object_id']) scope = '${row['name']}';
      }
    } else if (query['city_id'] != null) {
      for (final row in cities.asData?.value ?? <Map<String, dynamic>>[]) {
        if ('${row['id']}' == query['city_id']) scope = '${row['name']}';
      }
    }
    final period = query['date_from'] == null && query['date_to'] == null
        ? tr(context, 'За всё время')
        : '${query['date_from'] ?? '…'} — ${query['date_to'] ?? '…'}';
    final totals = rows.asData?.value ?? const <Map<String, dynamic>>[];
    final metrics = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (rows.isLoading)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (rows.hasError)
          Column(
            children: [
              AppText(adminError(rows.error!)),
              TextButton(
                onPressed: () => ref.invalidate(managementListProvider(_path)),
                child: const AppText('Повторить'),
              ),
            ],
          )
        else if (totals.isEmpty)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: AppText('Подтверждённых операций за выбранный период нет.'),
          ),
        for (final row in totals) _AnalyticsTotals(row: row),
      ],
    );
    return Column(
      children: [
        Expanded(
          child: ColoredBox(
            color: AppColors.executiveHeader,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.xl),
              ),
              child: Material(
                color: theme.colorScheme.surfaceContainerLow,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.lg,
                  ),
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: MaterialMonthSelector(
                              value: _month,
                              padding: EdgeInsets.zero,
                              label:
                                  query['date_from'] == null &&
                                      query['date_to'] == null
                                  ? 'За всё время'
                                  : null,
                              onChanged: _monthChanged,
                            ),
                          ),
                          IconButton(
                            key: const Key('finance_filters'),
                            tooltip: tr(context, 'Фильтры отчёта'),
                            onPressed: _filters,
                            icon: Badge(
                              isLabelVisible: filtered,
                              child: const Icon(
                                LucideIcons.slidersHorizontal,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            '$period${scope == null ? '' : ' · ${_cityLabel(scope)}'}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        if (filtered)
                          TextButton(
                            onPressed: () =>
                                setState(() => _path = '/boss/finance'),
                            child: const AppText('Сбросить'),
                          ),
                      ],
                    ),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        ActionChip(
                          key: const Key('finance_city_filter'),
                          avatar: const Icon(
                            LucideIcons.mapPin,
                            size: AppSpacing.md,
                          ),
                          label: AppText(cityName ?? 'Все города'),
                          onPressed: _filters,
                        ),
                        ActionChip(
                          key: const Key('finance_object_filter'),
                          avatar: const Icon(
                            LucideIcons.building2,
                            size: AppSpacing.md,
                          ),
                          label: AppText(objectName ?? 'Все объекты'),
                          onPressed: _filters,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final chart = FinanceTrend(
                          path: _path,
                          currencies: totals
                              .map((r) => '${r['currency']}')
                              .toList(),
                        );
                        if (constraints.maxWidth >= 800) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: metrics),
                              const SizedBox(width: AppSpacing.lg),
                              Expanded(child: chart),
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            metrics,
                            const SizedBox(height: AppSpacing.sm),
                            chart,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            appBar: AppBar(
                              title: const AppText('Финансы по объектам'),
                            ),
                            body: const SafeArea(
                              top: false,
                              child: BossObjectsScreen(),
                            ),
                          ),
                        ),
                      ),
                      icon: const Icon(LucideIcons.building2, size: 18),
                      label: const AppText('Финансы по объектам'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AnalyticsTotals extends StatelessWidget {
  const _AnalyticsTotals({required this.row});
  final Map<String, dynamic> row;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = '${row['currency']}';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            currency,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: i == 1
                            ? theme.colorScheme.errorContainer
                            : AppColors.successContainer,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Icon(
                        [
                          LucideIcons.wallet,
                          LucideIcons.receipt,
                          LucideIcons.chartNoAxesCombined,
                        ][i],
                        size: 22,
                        color: i == 1
                            ? theme.colorScheme.error
                            : AppColors.success,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppText(
                            ['Доходы', 'Расходы', 'Прибыль'][i],
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              financeAmount(
                                row[[
                                  'approved_revenue',
                                  'approved_expenses',
                                  'net_profit',
                                ][i]],
                                currency,
                              ),
                              maxLines: 1,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FinanceFilters extends ConsumerStatefulWidget {
  const _FinanceFilters({required this.query});
  final Map<String, String> query;
  @override
  ConsumerState<_FinanceFilters> createState() => _FinanceFiltersState();
}

class _FinanceFiltersState extends ConsumerState<_FinanceFilters> {
  late final _from = TextEditingController(text: widget.query['date_from']);
  late final _to = TextEditingController(text: widget.query['date_to']);
  late String? _city = widget.query['city_id'];
  late String? _object = widget.query['object_id'];
  String? _error;
  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  Future<void> _date(TextEditingController controller) async {
    final selected = await showMaterialDatePicker(
      context,
      initialDate: DateTime.tryParse(controller.text) ?? DateTime.now(),
    );
    if (mounted && selected != null) {
      setState(
        () => controller.text = selected.toIso8601String().substring(0, 10),
      );
    }
  }

  void _apply() {
    bool valid(String value) {
      final date = DateTime.tryParse(value);
      return value.isEmpty ||
          (date != null &&
              RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) &&
              date.toIso8601String().substring(0, 10) == value);
    }

    final from = _from.text.trim();
    final to = _to.text.trim();
    if (!valid(from) || !valid(to)) {
      setState(() => _error = 'Введите даты в формате ГГГГ-ММ-ДД.');
      return;
    }
    if (from.isNotEmpty && to.isNotEmpty && to.compareTo(from) < 0) {
      setState(
        () => _error = 'Дата окончания не может быть раньше даты начала.',
      );
      return;
    }
    Navigator.pop(context, <String, String>{
      if (from.isNotEmpty) 'date_from': from,
      if (to.isNotEmpty) 'date_to': to,
      'city_id': ?_city,
      'object_id': ?_object,
    });
  }

  @override
  Widget build(BuildContext context) {
    final cities = ref.watch(managementListProvider('/cities'));
    final objects = ref.watch(managementListProvider('/boss/objects'));
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppSpacing.md),
            _FinanceDateField(
              label: 'Дата с',
              controller: _from,
              onTap: () => _date(_from),
            ),
            const SizedBox(height: AppSpacing.md),
            _FinanceDateField(
              label: 'Дата по',
              controller: _to,
              onTap: () => _date(_to),
            ),
            const SizedBox(height: AppSpacing.md),
            MaterialSelectField<String>(
              key: ValueKey('city:$_city'),
              initialValue: _city ?? '',
              decoration: InputDecoration(labelText: tr(context, 'Город')),
              items: [
                const DropdownMenuItem(value: '', child: AppText('Все города')),
                for (final city
                    in cities.asData?.value ?? <Map<String, dynamic>>[])
                  DropdownMenuItem(
                    value: '${city['id']}',
                    child: Text(_cityLabel('${city['name']}')),
                  ),
              ],
              onChanged: cities.hasValue
                  ? (value) => setState(() {
                      _city = value == '' ? null : value;
                      _object = null;
                    })
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            MaterialSelectField<String>(
              key: ValueKey('object:$_city:$_object'),
              initialValue: _object ?? '',
              decoration: InputDecoration(labelText: tr(context, 'Объект')),
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: AppText('Все объекты'),
                ),
                for (final object
                    in objects.asData?.value ?? <Map<String, dynamic>>[])
                  if (_city == null || object['city_id'] == _city)
                    DropdownMenuItem(
                      value: '${object['id']}',
                      child: Text(
                        '${object['name']}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
              ],
              onChanged: objects.hasValue
                  ? (value) =>
                        setState(() => _object = value == '' ? null : value)
                  : null,
            ),
            if (cities.hasError || objects.hasError)
              TextButton(
                onPressed: () {
                  ref.invalidate(managementListProvider('/cities'));
                  ref.invalidate(managementListProvider('/boss/objects'));
                },
                child: const AppText(
                  'Не удалось загрузить справочники. Повторить',
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: AppText(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(onPressed: _apply, child: const AppText('Применить')),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => Navigator.pop(context, <String, String>{}),
              child: const AppText('Сбросить'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FinanceDateField extends StatelessWidget {
  const _FinanceDateField({
    required this.label,
    required this.controller,
    required this.onTap,
  });
  final String label;
  final TextEditingController controller;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    readOnly: true,
    onTap: onTap,
    decoration: InputDecoration(
      labelText: tr(context, label),
      suffixIcon: IconButton(
        tooltip: tr(context, 'Выбрать дату'),
        onPressed: onTap,
        icon: const Icon(LucideIcons.calendarDays),
      ),
    ),
  );
}

String _cityLabel(String name) =>
    const {
      'Belgorod': 'Белгород',
      'Kursk': 'Курск',
      'Lipetsk': 'Липецк',
      'Oryol': 'Орёл',
      'Orel': 'Орёл',
      'Voronezh': 'Воронеж',
    }[name] ??
    name;
