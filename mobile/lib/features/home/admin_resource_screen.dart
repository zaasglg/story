import 'object_details_screen.dart';
import 'boss_object_finance_screen.dart';
import 'private_bank_details.dart';
import '../../core/widgets/record_card.dart';
import '../../core/widgets/lazy_load_footer.dart';
import '../../core/widgets/record_details_sheet.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';

import 'dart:async';

import '../../app/design_tokens.dart';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/material_select_field.dart';
import '../../core/widgets/material_date_picker.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../auth/data/auth_repository.dart';
import 'admin_form.dart';
import 'admin_resources.dart';
import 'boss_ledger_screen.dart';
import 'management_repository.dart';
import 'payment_presentation.dart';
import 'work_authorization_summary.dart';
import 'object_calendar_summary.dart';
import 'record_display_fields.dart';
import 'finance_operation_details.dart';
import 'company_bank_details.dart';
import 'city_timezones.dart';
import 'schedule_summary.dart';
import '../../core/localization/work_duration.dart';
import '../../core/widgets/employee_photo.dart';

class _RecordAction {
  const _RecordAction({
    required this.onPressed,
    required this.label,
    this.icon,
    this.primary = false,
  });
  final bool primary;
  final VoidCallback onPressed;
  final Widget label;
  final Widget? icon;
}

class AdminResourceScreen extends ConsumerStatefulWidget {
  const AdminResourceScreen({
    required this.resource,
    this.query = '',
    this.initialCity,
    this.initialSearch = '',
    super.key,
  });
  final AdminResource resource;
  final String query;
  final String? initialCity;
  final String initialSearch;

  @override
  ConsumerState<AdminResourceScreen> createState() =>
      _AdminResourceScreenState();
}

class _AdminResourceScreenState extends ConsumerState<AdminResourceScreen> {
  String _search = '';
  final _searchInput = TextEditingController();
  final _from = TextEditingController();
  final _to = TextEditingController();
  Timer? _debounce;
  String _sort = 'date';
  String _direction = 'desc';
  String? _status;
  String? _paymentType;
  bool get _payments => resource.path == '/admin/financial-requests';
  bool get _authorizations => resource.path == '/admin/work-authorizations';
  bool get _objectCalendar => resource.path == '/admin/object-calendar';
  String? _city;
  String? _filterError;
  final _filterRevision = ValueNotifier<int>(0);
  bool _filterDrawerOpen = false;
  static const _pageSize = 25;
  ManagementPage? _metadata;
  String? _dateFrom;
  String? _dateTo;
  final _busy = <String>{};
  Map<String, String> _workerNames = {};
  int _page = 0;
  AdminResource get resource => widget.resource;
  bool get _catalog =>
      (resource.path.startsWith('/admin/') &&
          resource.path != '/admin/salary-ledger') ||
      resource.path == '/boss/objects';
  String get _catalogName => resource.path.split('/').skip(2).join('-');
  String get _catalogPath => Uri(
    path: '/admin/catalog/$_catalogName',
    queryParameters: {
      if (resource.path == '/admin/expenses' && widget.query.isNotEmpty)
        ...Uri.splitQueryString(
          widget.query.startsWith('?')
              ? widget.query.substring(1)
              : widget.query,
        ),
      'q': _search,
      'sort': _sort,
      'direction': _direction,
      'limit': '$_pageSize',
      'offset': '0',
      'status': ?_status,
      if (_payments) 'type': ?_paymentType,
      'city_id': ?_city,
      'date_from': ?_dateFrom,
      'date_to': ?_dateTo,
    },
  ).toString();
  String get _listPath => resource.path == '/admin/salary-ledger'
      ? Uri(
          path: resource.path,
          queryParameters: {'limit': '$_pageSize', 'offset': '0', 'q': _search},
        ).toString()
      : resource.path == '/admin/assignments'
      ? '/admin/workers'
      : resource.path.endsWith('/expenses')
      ? '${resource.path}?limit=$_pageSize&offset=0'
      : '${resource.path}${widget.query}';

  @override
  void initState() {
    super.initState();
    _city = widget.initialCity;
    _search = widget.initialSearch;
    _searchInput.text = _search;
  }

  final _messages = GlobalKey<ScaffoldMessengerState>();

  void _refresh() {
    setState(() => _page = 0);
    ref.invalidate(managementListProvider);
    ref.invalidate(managementPageProvider);
    ref.invalidate(managementRecordProvider);
  }

  Future<void> _pickFilterDate(TextEditingController controller) async {
    final initial = DateTime.tryParse(controller.text) ?? DateTime.now();
    final date = await showMaterialDatePicker(context, initialDate: initial);
    if (date != null) {
      controller.text = date.toIso8601String().substring(0, 10);
    }
  }

  @override
  void didUpdateWidget(covariant AdminResourceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resource.path != resource.path ||
        oldWidget.query != widget.query) {
      _debounce?.cancel();
      _searchInput.clear();
      _from.clear();
      _to.clear();
      _search = '';
      _sort = 'date';
      _direction = 'desc';
      _status = null;
      _city = null;
      _dateFrom = null;
      _dateTo = null;
      _filterError = null;
      _page = 0;
      _metadata = null;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _filterRevision.dispose();
    _searchInput.dispose();
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  void _updateFilters(VoidCallback update) {
    setState(update);
    _filterRevision.value++;
  }

  Future<void> _openFilterDrawer() async {
    if (_filterDrawerOpen) return;
    _filterDrawerOpen = true;
    try {
      await showGeneralDialog<void>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: true,
        barrierLabel: tr(context, 'Закрыть'),
        transitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (drawerContext, _, _) => Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Consumer(
            builder: (context, drawerRef, _) => ValueListenableBuilder<int>(
              valueListenable: _filterRevision,
              builder: (context, _, _) => _ResourceFilterDrawer(
                onClose: () => Navigator.of(drawerContext).pop(),
                child: _browseControls(_metadata, drawerRef),
              ),
            ),
          ),
        ),
        transitionBuilder: (context, animation, _, child) => SlideTransition(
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

  void _dates() {
    DateTime? parse(String text) {
      final date = DateTime.tryParse(text);
      return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text) &&
              date?.toIso8601String().substring(0, 10) == text
          ? date
          : null;
    }

    final from = _from.text.trim();
    final to = _to.text.trim();
    if ((from.isNotEmpty && parse(from) == null) ||
        (to.isNotEmpty && parse(to) == null) ||
        (from.isNotEmpty && to.isNotEmpty && from.compareTo(to) > 0)) {
      _updateFilters(
        () => _filterError =
            'Укажите даты ГГГГ-ММ-ДД: начало не позже окончания.',
      );
      return;
    }
    _updateFilters(() {
      _filterError = null;
      _dateFrom = from.isEmpty ? null : from;
      _dateTo = to.isEmpty ? null : to;
      _page = 0;
    });
  }

  Widget _browseControls(ManagementPage? page, WidgetRef drawerRef) => Column(
    children: [
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: PopupMenuButton<String>(
              tooltip: tr(context, 'Сортировка'),
              initialValue: _sort,
              itemBuilder: (context) => [
                for (final sort in page?.sorts ?? ['date'])
                  PopupMenuItem(
                    value: sort,
                    child: AppText(
                      const {
                        'date': 'По дате',
                        'name': 'По названию / ФИО',
                        'amount': 'По сумме',
                        'status': 'По статусу',
                      }[sort]!,
                    ),
                  ),
              ],
              onSelected: (value) => _updateFilters(() {
                _sort = value;
                _page = 0;
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 4,
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.arrowUpDown,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppText(
                        const {
                              'date': 'По дате',
                              'name': 'По имени',
                              'amount': 'По сумме',
                              'status': 'По статусу',
                            }[_sort] ??
                            'Сортировка',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(LucideIcons.chevronDown, size: 16),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: tr(
              context,
              _direction == 'asc' ? 'По возрастанию' : 'По убыванию',
            ),
            onPressed: () => _updateFilters(() {
              _direction = _direction == 'asc' ? 'desc' : 'asc';
              _page = 0;
            }),
            icon: Icon(
              _direction == 'asc' ? LucideIcons.arrowUp : LucideIcons.arrowDown,
            ),
          ),
        ],
      ),
      ...[
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            if (page?.statuses.isNotEmpty == true)
              SizedBox(
                width: double.infinity,
                child: MaterialSelectField<String>(
                  key: ValueKey('status-$_status'),
                  initialValue: _status,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: 'Статус')
                      .localized(context),
                  items: [
                    const DropdownMenuItem<String>(
                      value: null,
                      child: AppText('Все статусы'),
                    ),
                    for (final status in page!.statuses)
                      DropdownMenuItem(
                        value: status,
                        child: AppText(adminValue(status)),
                      ),
                  ],
                  onChanged: (value) => _updateFilters(() {
                    _status = value;
                    _page = 0;
                  }),
                ),
              ),
            if (page?.hasCity == true)
              SizedBox(
                width: double.infinity,
                child: drawerRef
                    .watch(managementListProvider('/cities'))
                    .when(
                      loading: () => const LinearProgressIndicator(),
                      error: (_, _) => TextButton(
                        onPressed: () =>
                            ref.invalidate(managementListProvider('/cities')),
                        child: const AppText('Повторить загрузку городов'),
                      ),
                      data: (cities) => MaterialSelectField<String>(
                        key: ValueKey('city-$_city'),
                        initialValue: _city,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: 'Город')
                            .localized(context),
                        items: [
                          const DropdownMenuItem<String>(
                            value: null,
                            child: AppText('Все города'),
                          ),
                          for (final city in cities)
                            DropdownMenuItem(
                              value: city['id'] as String,
                              child: AppText('${city['name']}'),
                            ),
                        ],
                        onChanged: (value) => _updateFilters(() {
                          _city = value;
                          _page = 0;
                        }),
                      ),
                    ),
              ),
            SizedBox(
              width: double.infinity,
              child: TextField(
                controller: _from,
                readOnly: true,
                onTap: () => _pickFilterDate(_from),
                decoration: InputDecoration(
                  labelText: 'Дата с',
                  suffixIcon: IconButton(
                    tooltip: tr(context, 'Выбрать дату'),
                    onPressed: () => _pickFilterDate(_from),
                    icon: const Icon(LucideIcons.calendarDays),
                  ),
                ).localized(context),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: TextField(
                controller: _to,
                readOnly: true,
                onTap: () => _pickFilterDate(_to),
                decoration: InputDecoration(
                  labelText: 'Дата по',
                  suffixIcon: IconButton(
                    tooltip: tr(context, 'Выбрать дату'),
                    onPressed: () => _pickFilterDate(_to),
                    icon: const Icon(LucideIcons.calendarDays),
                  ),
                ).localized(context),
              ),
            ),
            TextButton(
              onPressed: _dates,
              child: const AppText('Применить даты'),
            ),
            TextButton(
              onPressed: () => _updateFilters(() {
                _debounce?.cancel();
                _searchInput.clear();
                _search = '';
                _status = null;
                _city = null;
                _from.clear();
                _to.clear();
                _dateFrom = null;
                _dateTo = null;
                _filterError = null;
                _page = 0;
                _sort = 'date';
                _direction = 'desc';
              }),
              child: const AppText('Сбросить'),
            ),
          ],
        ),
        if (_filterError != null)
          AppText(
            _filterError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ],
  );

  Future<void> _form({
    Map<String, dynamic>? item,
    String? title,
    List<AdminField>? fields,
    String? endpoint,
    String? method,
  }) async {
    final editing = item != null;
    final initial = Map<String, dynamic>.of(item ?? {});
    if (_payments && item == null && _paymentType != null) {
      initial['type'] = _paymentType;
    }
    if (resource.path == '/admin/assignments' && item != null) {
      initial.addAll(
        Map<String, dynamic>.from(item['assignment'] as Map? ?? {}),
      );
    }
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminForm(
          title:
              title ??
              '${editing ? 'Изменить' : 'Добавить'}: ${resource.title}',
          fields: fields ?? (editing ? resource.editFields! : resource.fields),
          endpoint:
              endpoint ??
              (editing ? '${resource.path}/${item['id']}' : resource.path),
          method: method ?? (editing ? resource.editMethod : 'POST'),
          initial: initial,
          idempotent: resource.path == '/admin/financial-requests',
          submitLabel: resource.path == '/admin/financial-requests'
              ? 'Отправить на одобрение'
              : 'Сохранить',
          description: resource.path == '/admin/financial-requests'
              ? 'До одобрения руководителя заявка не входит в итоговый расчёт. Сумму штрафа укажите без минуса.'
              : null,
        ),
      ),
    );
    if (saved == true && mounted) {
      _refresh();
      _messages.currentState!.showSnackBar(
        SnackBar(
          content: AppText(
            resource.path == '/admin/financial-requests'
                ? 'Запрос отправлен. Ожидайте одобрения руководителя.'
                : 'Сохранено',
          ),
        ),
      );
    }
  }

  Future<void> _create() async {
    if (resource.path == '/admin/assignments') {
      final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const _AssignmentCreator()),
      );
      if (saved == true && mounted) _refresh();
    } else {
      await _form(
        title: resource.path == '/admin/schedules' ? 'Новая смена' : null,
      );
    }
  }

  Future<void> _action(
    Map<String, dynamic> item,
    String label,
    String endpoint, {
    String method = 'POST',
    Map<String, dynamic>? data,
    String? explanation,
  }) async {
    final id = '${item['id']}';
    if (_busy.contains(id)) return;
    final review = TextEditingController();
    final profileDecision = endpoint.endsWith('/decision');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: AppText('$label?'),
        content: profileDecision
            ? TextField(
                controller: review,
                maxLength: 1000,
                maxLines: 3,
                decoration: InputDecoration(labelText: 'Комментарий сотруднику')
                    .localized(context),
              )
            : AppText(
                explanation ??
                    'Проверьте запись перед подтверждением действия.',
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: AppText(label),
          ),
        ],
      ),
    );
    final note = review.text.trim();
    review.dispose();
    if (confirmed != true || !mounted) return;
    if (profileDecision && note.isNotEmpty) {
      data = {...?data, 'review_note': note};
    }
    setState(() => _busy.add(id));
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .request<dynamic>(
            endpoint,
            data: data,
            options: Options(method: method),
          );
      if (mounted) {
        _refresh();
        _messages.currentState!.showSnackBar(
          const SnackBar(content: AppText('Выполнено')),
        );
      }
    } catch (error) {
      if (mounted &&
          error is DioException &&
          error.response?.data is Map &&
          (error.response?.data as Map)['error'] is Map &&
          ((error.response?.data as Map)['error'] as Map)['code'] ==
              'stale_expense') {
        Navigator.of(context).popUntil((route) => route is! PopupRoute);
        _refresh();
      }
      if (mounted) {
        _messages.currentState!.showSnackBar(
          SnackBar(
            content: AppText(adminError(error)),
            action: SnackBarAction(label: 'Обновить', onPressed: _refresh),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _requestSalaryChange(Map<String, dynamic> item) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminForm(
          title: 'Запрос на изменение зарплаты',
          submitLabel: 'Отправить на одобрение',
          description:
              '${_title(item, _workerNames)} · ${item['currency']}\nДо одобрения руководителя действует прежняя сумма.',
          endpoint: '/admin/salary-ledger/${item['id']}/change-requests',
          idempotent: true,
          lockedFields: const {'expected_amount'},
          fixedValues: {'expected_revision': item['expected_revision']},
          initial: {
            'expected_amount': item['amount'],
            'expected_revision': item['expected_revision'],
          },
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
            AdminField('reason', 'Причина изменения', maxLength: 2000),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      _refresh();
      _messages.currentState?.showSnackBar(
        const SnackBar(
          content: AppText(
            'Запрос отправлен. Ожидайте одобрения руководителя.',
          ),
        ),
      );
    }
  }

  List<_RecordAction> _actions(Map<String, dynamic> item) {
    if (item['payroll_entry_id'] != null &&
        resource.path.endsWith('/expenses')) {
      return [];
    }
    final id = item['id'];
    final path = resource.path;
    if (_busy.contains('$id')) return [];
    final revoked = item['revoked_at'] != null;
    final approvalEffect =
        const {
          'ADVANCE': 'Одобренный аванс уменьшит остаток к выплате.',
          'PENALTY': 'Одобренный штраф уменьшит начисленную сумму.',
          'PAYMENT': 'Одобренная выплата уменьшит остаток к выплате.',
        }[item['type']] ??
        'Одобрение добавит начисление сотруднику.';
    return [
      if (path == '/boss/objects')
        _RecordAction(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(title: Text('${item['name']}')),
                body: SafeArea(
                  top: false,
                  child: BossObjectFinanceScreen(workObject: item),
                ),
              ),
            ),
          ),
          icon: const Icon(LucideIcons.chartNoAxesCombined, size: 18),
          label: const AppText('Финансы объекта'),
          primary: true,
        ),

      if (path == '/admin/salary-ledger' && item['status'] != 'PENDING_BOSS')
        _RecordAction(
          onPressed: () => _requestSalaryChange(item),
          icon: const Icon(LucideIcons.filePenLine),
          label: const AppText('Запросить изменение'),
          primary: true,
        ),
      if (path == '/boss/pending-approvals' &&
          item['status'] == 'PENDING_BOSS') ...[
        _RecordAction(
          onPressed: () => _action(
            item,
            item['type'] == 'SALARY_CHANGE'
                ? 'Одобрить изменение зарплаты'
                : 'Одобрить выплату',
            '/boss/approvals/$id/approve',
            explanation: item['type'] == 'SALARY_CHANGE'
                ? '${_title(item, _workerNames)}: ${item['expected_amount']} → ${item['amount']} ${item['currency']}. После одобрения новая сумма будет применена.'
                : '${_title(item, _workerNames)} · ${adminValue(item['type'])}: ${item['amount']} ${item['currency']}, период ${item['period']}. $approvalEffect',
          ),
          icon: const Icon(LucideIcons.check),
          label: AppText(
            item['type'] == 'SALARY_CHANGE' ? 'Одобрить' : 'Одобрить выплату',
          ),
        ),
        _RecordAction(
          onPressed: () => _action(
            item,
            item['type'] == 'SALARY_CHANGE'
                ? 'Отклонить изменение зарплаты'
                : 'Отклонить выплату',
            '/boss/approvals/$id/reject',
            explanation: item['type'] == 'SALARY_CHANGE'
                ? 'Запрос будет отклонён. Текущая сумма ${item['expected_amount']} ${item['currency']} сохранится.'
                : 'Заявка на ${item['amount']} ${item['currency']} будет отклонена. Начисление не создаётся.',
          ),
          label: AppText(
            item['type'] == 'SALARY_CHANGE' ? 'Отклонить' : 'Отклонить выплату',
          ),
        ),
      ],
      if ((path == '/boss/revenues' || path == '/boss/expenses') &&
          item['status'] == 'DRAFT')
        _RecordAction(
          onPressed: () => _action(
            item,
            path == '/boss/revenues'
                ? 'Подтвердить доход'
                : 'Подтвердить расход',
            '$path/$id/approve',
            data: path == '/boss/expenses'
                ? {'expected_revision': item['revision']}
                : null,
            explanation:
                '${item['amount']} ${item['currency']} будет включено в финансовый отчёт.',
          ),
          icon: const Icon(LucideIcons.badgeCheck),
          label: AppText(
            path == '/boss/revenues'
                ? 'Подтвердить доход'
                : 'Подтвердить расход',
          ),
        ),
      if (path == '/boss/ledger')
        _RecordAction(
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => BossLedgerDetails(
                entry: item,
                workerName:
                    _workerNames[item['worker_user_id']] ??
                    'Начисление сотруднику',
              ),
            ),
          ),
          icon: const Icon(LucideIcons.history),
          label: const AppText('История / корректировка'),
        ),
      if (resource.editFields != null && !revoked)
        _RecordAction(
          onPressed: () => _form(item: item),
          primary: path != '/boss/objects',
          icon: const Icon(LucideIcons.pencil, size: 18),
          label: const AppText('Изменить'),
        ),
      if (resource.canDelete && path != '/admin/assignments')
        _RecordAction(
          onPressed: () => _action(
            item,
            'Архивировать',
            '$path/$id',
            method: 'DELETE',
            explanation: 'Запись будет убрана из действующих списков. История сохранится.',
          ),
          icon: const Icon(LucideIcons.archive, size: 18),
          label: const AppText('Архивировать'),
        ),
      if (path == '/admin/assignments') ...[
        _RecordAction(
          onPressed: () => _form(
            item: item,
            title: 'Изменить назначение',
            fields: resource.fields.skip(1).toList(),
            endpoint: '/admin/workers/$id/assignment',
            method: 'POST',
          ),
          icon: const Icon(LucideIcons.arrowLeftRight, size: 18),
          label: const AppText('Переназначить'),
        ),
        _RecordAction(
          onPressed: () => _action(
            item,
            'Завершить назначение',
            '/admin/workers/$id/assignment',
            method: 'DELETE',
            explanation: 'Сотрудник будет снят с текущей бригады и объекта. История назначения сохранится.',
          ),
          label: const AppText('Завершить'),
        ),
      ],
      if (path == '/admin/workers')
        _RecordAction(
          onPressed: () => _form(
            item: item,
            title: 'Назначить сотрудника',
            fields: adminResources['/admin/assignments']!.fields
                .skip(1)
                .toList(),
            endpoint: '/admin/workers/$id/assignment',
            method: 'POST',
          ),
          icon: const Icon(LucideIcons.userPlus, size: 18),
          label: const AppText('Назначить'),
        ),
      if (path == '/admin/equipment')
        _RecordAction(
          onPressed: () => _form(
            item: item,
            title: 'Изменение остатка',
            fields: const [
              AdminField(
                'delta',
                'Изменение количества (+ / −)',
                kind: AdminFieldKind.integer,
                min: -1000000,
                max: 1000000,
              ),
              AdminField('reason', 'Причина', maxLength: 255),
            ],
            endpoint: '$path/$id/stock',
            method: 'POST',
          ),
          icon: const Icon(LucideIcons.package, size: 18),
          label: const AppText('Остаток'),
        ),
      if (path == '/admin/equipment/issues' && item['return_date'] == null)
        _RecordAction(
          onPressed: () => _form(
            item: item,
            title: 'Возврат инвентаря',
            fields: const [
              AdminField(
                'return_date',
                'Дата возврата',
                kind: AdminFieldKind.date,
              ),
            ],
            endpoint: '$path/$id/return',
            method: 'POST',
          ),
          icon: const Icon(LucideIcons.packageCheck, size: 18),
          label: const AppText('Оформить возврат'),
        ),
      if (path == '/admin/financial-requests' &&
          item['status'] == 'PENDING_BOSS')
        _RecordAction(
          onPressed: () => _action(item, 'Отменить заявку', '$path/$id/cancel'),
          label: const AppText('Отменить заявку'),
        ),
      if (path == '/admin/change-requests' && item['status'] == 'PENDING') ...[
        _RecordAction(
          onPressed: () => _action(
            item,
            'Одобрить изменения',
            '$path/$id/decision',
            data: {'approve': true},
            explanation:
                'Запрошенные изменения будут применены к профилю сотрудника.',
          ),
          icon: const Icon(LucideIcons.check, size: 18),
          label: const AppText('Одобрить'),
        ),
        _RecordAction(
          onPressed: () => _action(
            item,
            'Отклонить изменения',
            '$path/$id/decision',
            data: {'approve': false},
          ),
          label: const AppText('Отклонить'),
        ),
      ],
      if (path == '/admin/work-authorizations' && !revoked)
        _RecordAction(
          onPressed: () => _action(
            item,
            'Отозвать разрешение',
            '$path/$id/revoke',
            explanation:
                'Этот документ больше не будет давать допуск к работе.',
          ),
          label: const AppText('Отозвать'),
        ),
    ];
  }

  String _title(Map<String, dynamic> item, Map<String, String> names) {
    if (_objectCalendar) {
      return '${item['object_name'] ?? names[item['object_id']] ?? 'Объект'}';
    }
    if (resource.path.endsWith('/tariffs')) {
      return '${item['object_name'] ?? names[item['object_id']] ?? 'Объект не указан'}';
    }
    return '${item['full_name'] ?? item['name'] ?? item['equipment_name'] ?? item['worker_name'] ?? names[item['worker_user_id']] ?? item['reference'] ?? item['reason'] ?? item['object_name'] ?? names[item['object_id']] ?? resource.title}';
  }

  String? _recordStatus(Map<String, dynamic> item) {
    if ((resource.path == '/admin/salary-ledger' ||
            [
              'SALARY_CHANGE',
              'BONUS',
              'PENALTY',
              'ADVANCE',
            ].contains(item['type'])) &&
        item['status'] == 'PENDING_BOSS') {
      return 'Ожидает одобрения';
    }
    final tariff = resource.path.endsWith('/tariffs');
    final clock = DateTime.now();
    final today = DateTime(clock.year, clock.month, clock.day);
    final begins = DateTime.tryParse('${item['effective_from']}');
    final ends = DateTime.tryParse('${item['effective_to']}');
    final tariffStatus = begins == null
        ? null
        : begins.isAfter(today)
        ? 'Запланирован'
        : ends != null && ends.isBefore(today)
        ? 'Завершён'
        : 'Действует';
    return tariff
        ? tariffStatus
        : item['revoked_at'] != null
        ? 'Отозвано'
        : item['status'] != null
        ? adminValue(item['status'])
        : null;
  }

  Widget _recordSubtitle(Map<String, dynamic> item, Map<String, String> names) {
    if (resource.path == '/admin/schedules') {
      return ScheduleSummary(item: item, names: names);
    }
    if (['BONUS', 'PENALTY', 'ADVANCE'].contains(item['type'])) {
      final sign = item['type'] == 'BONUS'
          ? '+'
          : item['type'] == 'PENALTY'
          ? '−'
          : '';
      return AppText(
        '${adminValue(item['type'])} · $sign${_compactNumber(item['amount'])} ${item['currency']}',
      );
    }
    if (item['type'] == 'SALARY_CHANGE') {
      return AppText(
        '${item['expected_amount']} → ${item['amount']} ${item['currency']}',
      );
    }
    if (resource.path == '/boss/personal-bank-accounts') {
      return AppText(
        '${item['bank_name'] ?? ''} · ${maskedBankIban('${item['iban'] ?? ''}')}',
      );
    }
    final tariff = resource.path.endsWith('/tariffs');
    final currency = '${item['currency'] ?? ''}';
    final amount = tariff ? item['rate_per_m3'] : item['amount'];
    final info = <String>[
      if (item['role'] != null) adminValue(item['role']),
      if (item['city_name'] != null || item['city'] != null)
        adminValue(item['city_name'] ?? item['city']),
      if (item['brigade_name'] != null) '${item['brigade_name']}',
      if (item['photo_is_demo'] == true) tr(context, 'Демо-фото'),
      if (resource.path.endsWith('/objects') &&
          (item['latitude'] == null || item['longitude'] == null))
        tr(context, 'Координаты не заданы'),
      if (item['work_date'] != null) adminValue(item['work_date']),
      if (item['effective_from'] != null)
        'С ${adminValue(item['effective_from'])}',
      if (item['effective_to'] != null)
        'По ${adminValue(item['effective_to'])}',
      if (item['available_quantity'] != null)
        'Доступно: ${item['available_quantity']}',
      if (item['timezone'] != null) '${item['timezone']}',
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (amount != null) ...[
            Text(
              '${_compactNumber(amount)} $currency${tariff ? '/м³' : ''}',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
          ],
          if (info.isNotEmpty) AppText(info.join(' · ')),
        ],
      ),
    );
  }

  String _display(dynamic value, Map<String, String> names) {
    if (value is Map) {
      return recordDisplayFields(Map<String, dynamic>.from(value)).entries
          .map((e) => '${adminLabel(e.key)}: ${_display(e.value, names)}')
          .join('\n');
    }
    return adminValue(names['$value'] ?? value);
  }

  bool _isWorkDayPath() =>
      resource.path == '/admin/work-days' || resource.path == '/boss/work-days';

  String _compactNumber(Object? value) {
    final number = num.tryParse('$value');
    if (number == null) return '—';
    return number.toStringAsFixed(number % 1 == 0 ? 0 : 2).replaceAll('.', ',');
  }

  Widget _workDaySummary(Map<String, dynamic> item) {
    final status = '${item['status']}';
    final statusColor = switch (status) {
      'APPROVED' => AppColors.tertiary,
      'REJECTED' => AppColors.error,
      _ => AppColors.secondary,
    };
    final currency = '${item['currency'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: AppText(
                  adminValue(status),
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (item['object_name'] != null)
                AppText(
                  '${item['object_name']}',
                  style: TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _WorkDayMetric(
                  label: 'Часы',
                  value: workDuration(
                    item['hours'],
                    minutes: item['worked_minutes'],
                  ),
                  icon: LucideIcons.clock,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _WorkDayMetric(
                  label: 'Объём',
                  value: '${_compactNumber(item['m3'])} м³',
                  icon: LucideIcons.box,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _WorkDayMetric(
                  label: 'Заработок',
                  value:
                      '${_compactNumber(item['daily_earnings'])}${currency.isEmpty ? '' : ' $currency'}',
                  icon: LucideIcons.banknote,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _WorkDayInfo(
            icon: LucideIcons.clock,
            label: 'Смена',
            value:
                '${adminValue(item['check_in'])} — ${adminValue(item['check_out'])}',
          ),
          if (item['brigade_name'] != null)
            _WorkDayInfo(
              icon: LucideIcons.users,
              label: 'Бригада',
              value: '${item['brigade_name']}',
            ),
          if (item['rate_per_m3'] != null)
            _WorkDayInfo(
              icon: LucideIcons.calculator,
              label: 'Тариф',
              value:
                  '${_compactNumber(item['rate_per_m3'])}${currency.isEmpty ? '' : ' $currency'} за м³',
            ),
        ],
      ),
    );
  }

  IconData _resourceIcon() {
    final path = resource.path;
    if (path.endsWith('/workers')) return LucideIcons.user;
    if (path.contains('brigade')) return LucideIcons.users;
    if (path.contains('object')) return LucideIcons.building2;
    if (path.contains('schedule')) return LucideIcons.calendarDays;
    if (path.contains('attendance')) return LucideIcons.userCheck;
    if (path.contains('work-days')) return LucideIcons.briefcaseBusiness;
    if (path.contains('equipment')) return LucideIcons.wrench;
    if (path.contains('tariff')) return LucideIcons.calculator;
    if (path.contains('expense')) return LucideIcons.receiptText;
    if (path.contains('financial')) return LucideIcons.banknote;
    if (path.contains('authorization')) return LucideIcons.shieldCheck;
    if (path.contains('change-request')) return LucideIcons.userRoundCog;
    return LucideIcons.fileText;
  }

  Widget _recordLeading(Map<String, dynamic> item) {
    final photoUrl = item['photo_url'] ?? item['equipment_photo_url'];
    final name = '${item['full_name'] ?? ''}'.trim();
    final initials = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first)
        .join()
        .toUpperCase();
    final fallback = resource.path == '/admin/workers' && initials.isNotEmpty
        ? AppText(
            initials,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          )
        : Icon(_resourceIcon(), size: 22, color: AppColors.primary);
    if (photoUrl != null) {
      return SizedBox(
        width: 44,
        height: 44,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(
            resource.path.endsWith('/workers') ? 22 : 12,
          ),
          child: EmployeePhoto(
            url: photoUrl as String?,
            fallback: Center(child: fallback),
          ),
        ),
      );
    }
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(
          resource.path.endsWith('/workers') ? 22 : 12,
        ),
      ),
      child: fallback,
    );
  }

  Widget _sheetActions(
    BuildContext sheetContext,
    Map<String, dynamic> item,
    List<_RecordAction> actions,
  ) {
    if (_busy.contains('${item['id']}')) {
      return const Center(child: AppText('Выполнение…'));
    }
    final primary = actions.where((action) => action.primary).firstOrNull;
    final more = actions.where((action) => !action.primary).toList();
    void run(_RecordAction action) {
      Navigator.pop(sheetContext);
      action.onPressed();
    }

    if ([
          'SALARY_CHANGE',
          'BONUS',
          'PENALTY',
          'ADVANCE',
        ].contains(item['type']) &&
        item['status'] == 'PENDING_BOSS' &&
        actions.length == 2) {
      return Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: () => run(actions[0]),
            icon: const Icon(LucideIcons.check),
            label: const AppText('Одобрить'),
          ),
          OutlinedButton(
            onPressed: () => run(actions[1]),
            child: const AppText('Отклонить'),
          ),
        ],
      );
    }
    final menu = PopupMenuButton<int>(
      tooltip: tr(context, 'Действия с записью'),
      onSelected: (index) => run(more[index]),
      itemBuilder: (context) => [
        for (var i = 0; i < more.length; i++)
          PopupMenuItem<int>(
            value: i,
            child: Row(
              children: [
                if (more[i].icon != null) ...[
                  more[i].icon!,
                  const SizedBox(width: 12),
                ],
                Flexible(child: more[i].label),
              ],
            ),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.ellipsis, size: 20),
            SizedBox(width: 8),
            Flexible(
              child: AppText(
                'Действия',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final edit = primary == null
            ? null
            : FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => run(primary),
                icon: primary.icon,
                label: primary.label,
              );
        if (constraints.maxWidth < 300 ||
            MediaQuery.textScalerOf(context).scale(14) > 19) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?edit,
              if (edit != null && more.isNotEmpty) const SizedBox(height: 8),
              if (more.isNotEmpty) menu,
            ],
          );
        }
        return Row(
          children: [
            if (edit != null) Expanded(child: edit),
            if (edit != null && more.isNotEmpty) const SizedBox(width: 10),
            if (more.isNotEmpty) Expanded(child: menu),
          ],
        );
      },
    );
  }

  Widget _sheetContent(Map<String, dynamic> item, Map<String, String> names) {
    Widget content(Map<String, dynamic> record, Map<String, String> labels) {
      if (resource.path == '/admin/schedules') {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AppText(
                'Запланированная смена',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              ScheduleSummary(item: record, names: labels),
              AppText(scheduleStatus(record)),
            ],
          ),
        );
      }
      if (resource.path == '/boss/bank-accounts') {
        return CompanyBankDetails(account: record);
      }
      if (resource.path.endsWith('/revenues') ||
          resource.path.endsWith('/expenses')) {
        return FinanceOperationDetails(
          record: record,
          names: labels,
          income: resource.path.endsWith('/revenues'),
        );
      }
      if (['BONUS', 'PENALTY', 'ADVANCE'].contains(record['type'])) {
        final sign = record['type'] == 'BONUS'
            ? '+'
            : record['type'] == 'PENALTY'
            ? '−'
            : '';
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RecordDetailField(
                label: 'Вид выплаты',
                value: adminValue(record['type']),
              ),
              RecordDetailField(
                label: 'Сумма',
                value: '$sign${record['amount']} ${record['currency']}',
              ),
              RecordDetailField(
                label: 'Расчётный месяц',
                value: adminValue(record['period']),
              ),
              RecordDetailField(
                label: 'Основание',
                value: '${record['reason']}',
              ),
              if (record['status'] == 'PENDING_BOSS') ...[
                const SizedBox(height: 12),
                const AppText(
                  'Ожидает одобрения руководителя. В итоговый расчёт не включено.',
                ),
              ],
              if (record['type'] == 'ADVANCE') ...[
                const SizedBox(height: 12),
                const AppText(
                  'Одобренный аванс уменьшает остаток к выплате, а не начисленную зарплату.',
                ),
              ],
            ],
          ),
        );
      }
      if (record['type'] == 'SALARY_CHANGE' ||
          resource.path == '/admin/salary-ledger') {
        final change = record['type'] == 'SALARY_CHANGE';
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (change)
                RecordDetailField(
                  label: 'Текущая сумма',
                  value: '${record['expected_amount']} ${record['currency']}',
                ),
              RecordDetailField(
                label: change ? 'Новая сумма' : 'Начислено',
                value: '${record['amount']} ${record['currency']}',
              ),
              RecordDetailField(
                label: 'Расчётный месяц',
                value: adminValue(record['period']),
              ),
              if (change)
                RecordDetailField(
                  label: 'Причина изменения',
                  value: '${record['reason']}',
                ),
              if (record['status'] == 'PENDING_BOSS') ...[
                const SizedBox(height: 12),
                const AppText(
                  'Ожидайте одобрения руководителя. Пока действует прежняя сумма.',
                ),
              ],
            ],
          ),
        );
      }
      if (resource.path == '/boss/personal-bank-accounts') {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: PrivateBankDetails(account: record),
        );
      }
      if (_isWorkDayPath()) return _workDaySummary(record);
      if (resource.path.endsWith('/tariffs')) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Text(
                '${_compactNumber(record['rate_per_m3'])} ${record['currency'] ?? ''}/м³',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            _genericSummary(
              record.entries
                  .where(
                    (e) =>
                        ['effective_from', 'effective_to'].contains(e.key) &&
                        e.value != null,
                  )
                  .toList(),
              labels,
            ),
          ],
        );
      }
      return _genericSummary(
        record.entries
            .where(
              (e) =>
                  e.value != null &&
                  ![
                    'id',
                    'created_by',
                    'updated_by',
                    'reviewed_by',
                    'archived_at',
                    'photo_url',
                    'photo_is_demo',
                    'equipment_photo_url',
                    'full_name',
                    'name',
                    'employee_id',
                    'status',
                    'expected_revision',
                    'revision',
                    'ledger_entry_id',
                  ].contains(e.key),
            )
            .toList(),
        labels,
      );
    }

    if (!_catalog) return content(item, names);
    final path = '/admin/catalog/$_catalogName/${item['id']}';
    return Consumer(
      builder: (context, ref, _) {
        return ref
            .watch(managementRecordProvider(path))
            .when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => Padding(
                padding: const EdgeInsets.all(16),
                child: TextButton(
                  onPressed: () =>
                      ref.invalidate(managementRecordProvider(path)),
                  child: AppText('${adminError(error)} Повторить'),
                ),
              ),
              data: (result) => content(
                {...item, ...Map<String, dynamic>.from(result['item'] as Map)},
                {
                  ...names,
                  ...Map<String, String>.from(result['labels'] as Map? ?? {}),
                },
              ),
            );
      },
    );
  }

  Widget _genericSummary(
    List<MapEntry<String, dynamic>> entries,
    Map<String, String> names,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final available = constraints.maxWidth - 48;
      final width = available >= 600 ? (available - 24) / 2 : available;
      const wideKeys = {
        'address',
        'comment',
        'reason',
        'body',
        'changes',
        'review_note',
        'assignment',
      };
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
        child: Wrap(
          spacing: 24,
          runSpacing: 0,
          children: [
            for (final entry in recordDisplayFields(
              Map.fromEntries(entries),
            ).entries)
              SizedBox(
                width: wideKeys.contains(entry.key) ? available : width,
                child: entry.key == 'assignment' && entry.value is Map
                    ? _AssignmentDetails(
                        assignment: Map<String, dynamic>.from(
                          entry.value as Map,
                        ),
                        names: names,
                      )
                    : RecordDetailField(
                        label: adminLabel(entry.key),
                        value: _display(entry.value, names),
                      ),
              ),
          ],
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final names = <String, String>{};
    final boss = resource.path.startsWith('/boss/');
    final paginated =
        _catalog ||
        resource.path.endsWith('/expenses') ||
        resource.path == '/admin/salary-ledger';
    final catalogPages = [
      if (_catalog)
        for (var i = 0; i <= _page; i++)
          ref.watch(managementPageProvider(lazyPagePath(_catalogPath, i))),
    ];
    final listPages = [
      if (!_catalog)
        for (var i = 0; i <= (paginated ? _page : 0); i++)
          ref.watch(
            managementListProvider(
              paginated ? lazyPagePath(_listPath, i) : _listPath,
            ),
          ),
    ];
    final pageValue = _catalog ? catalogPages.first : null;
    final currentPage = pageValue?.asData?.value;
    if (currentPage != null) _metadata = currentPage;
    if (_catalog) {
      for (final page in catalogPages) {
        names.addAll(page.asData?.value.labels ?? {});
      }
    }
    for (final source in [
      if (!_catalog) ...[
        boss ? '/boss/workers' : '/admin/workers',
        '/cities',
        boss ? '/boss/objects' : '/admin/objects',
        if (!boss) ...['/admin/brigades', '/admin/masters', '/admin/equipment'],
      ],
    ]) {
      final records =
          ref.watch(managementListProvider(source)).asData?.value ?? [];
      for (final item in records) {
        names['${item['id']}'] = '${item['full_name'] ?? item['name']}';
      }
    }
    _workerNames = names;
    final value = _catalog
        ? pageValue!.whenData(
            (_) => mergeLazyRecords(
              catalogPages.map((page) => page.value?.items ?? []),
            ),
          )
        : listPages.first.whenData(
            (_) => mergeLazyRecords(listPages.map((page) => page.value ?? [])),
          );
    final latestLoading = _catalog
        ? catalogPages.any((page) => page.isLoading)
        : listPages.any((page) => page.isLoading);
    final latestFailed = _catalog
        ? catalogPages.any((page) => page.hasError)
        : listPages.any((page) => page.hasError);
    final latestRows = _catalog
        ? catalogPages.last.asData?.value.items
        : listPages.last.asData?.value;
    final hasMore =
        paginated &&
        (latestRows == null ||
            (latestRows.isNotEmpty &&
                (_catalog
                    ? (_page * _pageSize + latestRows.length <
                          (currentPage?.total ?? 0))
                    : latestRows.length == _pageSize)));
    final firstPath = _catalog ? _catalogPath : _listPath;
    final queryKey = '$firstPath:$_search';
    void retryPage() {
      for (var i = 0; i <= _page; i++) {
        if (_catalog && catalogPages[i].hasError) {
          ref.invalidate(managementPageProvider(lazyPagePath(_catalogPath, i)));
        } else if (!_catalog && listPages[i].hasError) {
          ref.invalidate(managementListProvider(lazyPagePath(_listPath, i)));
        }
      }
    }

    return ScaffoldMessenger(
      key: _messages,
      child: LayoutBuilder(
        builder: (context, constraints) => Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surface,
          floatingActionButton: resource.canCreate
              ? FloatingActionButton.extended(
                  heroTag: this,
                  elevation: 0,
                  highlightElevation: 0,
                  onPressed: _create,
                  icon: const Icon(LucideIcons.plus, size: 20),
                  label: AppText(
                    resource.path == '/admin/schedules'
                        ? 'Назначить смену'
                        : _authorizations
                        ? 'Выдать разрешение'
                        : _objectCalendar
                        ? 'Настроить день'
                        : 'Добавить',
                  ),
                )
              : null,
          body: Column(
            children: [
              if (_payments)
                PaymentTypeTabs(
                  selected: _paymentType,
                  onChanged: (type) => setState(() {
                    _paymentType = type;
                    _page = 0;
                  }),
                ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * .52,
                ),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: AppText(
                                resource.path == '/admin/workers'
                                    ? 'Команда${currentPage == null ? '' : ' · ${currentPage.total}'}'
                                    : '${resource.path == '/boss/bank-accounts'
                                          ? tr(context, 'Счета компании')
                                          : resource.path == '/admin/cities'
                                          ? tr(context, 'Города')
                                          : resource.path == '/admin/schedules'
                                          ? tr(context, 'Запланированные смены')
                                          : _authorizations
                                          ? tr(context, 'Разрешения на работу')
                                          : resource.path.endsWith('/objects')
                                          ? tr(context, 'Объекты')
                                          : tr(context, 'Записи')}${currentPage == null ? '' : ' · ${currentPage.total}'}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -.5,
                                ),
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: tr(context, 'Обновить'),
                                  onPressed: _refresh,
                                  icon: const Icon(LucideIcons.refreshCw),
                                ),
                                if (resource.note != null &&
                                    resource.path != '/admin/cities')
                                  Tooltip(
                                    message: tr(context, resource.note!),
                                    child: const Padding(
                                      padding: EdgeInsets.all(12),
                                      child: Icon(LucideIcons.info, size: 20),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (_objectCalendar) ...[
                          const AppText(
                            'Настройте особые рабочие и выходные дни объекта. Эти дни учитываются в расписании всех его сотрудников.',
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        if (_authorizations) ...[
                          const AppText(
                            'Разрешения сотрудников на работу и сроки их действия. Нажмите на карточку, чтобы изменить или отозвать разрешение.',
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        if (resource.path == '/admin/schedules') ...[
                          const AppText(
                            'План выхода сотрудников: кто, где и во сколько работает. Фактические отметки — в табеле.',
                          ),
                          const SizedBox(height: 12),
                          TextButton.icon(
                            onPressed: _openFilterDrawer,
                            icon: const Icon(
                              LucideIcons.calendarRange,
                              size: 18,
                            ),
                            label: const AppText('Выбрать период и объект'),
                          ),
                          const SizedBox(height: 8),
                        ],
                        TextField(
                          controller: _searchInput,
                          decoration: InputDecoration(
                            hintText: _objectCalendar
                                ? 'Поиск объекта или причины'
                                : _authorizations
                                ? 'Поиск сотрудника'
                                : resource.path == '/admin/schedules'
                                ? 'Поиск сотрудника или объекта'
                                : resource.path == '/admin/cities'
                                ? 'Поиск города'
                                : resource.path == '/boss/objects'
                                ? 'Поиск объекта'
                                : resource.path == '/admin/workers'
                                ? 'Поиск сотрудника'
                                : 'Поиск по записям',
                            prefixIcon: Icon(LucideIcons.search),
                            suffixIcon: _catalog
                                ? IconButton(
                                    tooltip: tr(context, 'Фильтры'),
                                    isSelected:
                                        _status != null ||
                                        _city != null ||
                                        _dateFrom != null ||
                                        _dateTo != null,
                                    onPressed: _openFilterDrawer,
                                    icon: const Icon(
                                      LucideIcons.slidersHorizontal,
                                      size: 20,
                                    ),
                                  )
                                : null,
                            filled: true,

                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ).localized(context),
                          onChanged: (text) {
                            _debounce?.cancel();
                            if (_catalog) {
                              _debounce = Timer(
                                const Duration(milliseconds: 300),
                                () {
                                  if (mounted) {
                                    setState(() {
                                      _search = text.trim();
                                      _page = 0;
                                    });
                                  }
                                },
                              );
                            } else {
                              setState(
                                () => _search = text.toLowerCase().trim(),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: value.when(
                  skipError: false,
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppText(adminError(error)),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _refresh,
                            child: const AppText('Повторить'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  data: (records) {
                    final items = records
                        .where(
                          (item) =>
                              (_catalog ||
                                  resource.path != '/admin/assignments' ||
                                  item['assignment'] != null) &&
                              (_catalog ||
                                  _search.isEmpty ||
                                  _display(
                                    item,
                                    names,
                                  ).toLowerCase().contains(_search)),
                        )
                        .toList();
                    return RefreshIndicator(
                      onRefresh: () async => _refresh(),
                      child: ListView.separated(
                        key: ValueKey(queryKey),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                        itemCount:
                            (items.isEmpty ? 1 : items.length) +
                            (paginated ? 1 : 0),
                        separatorBuilder: (_, _) => const SizedBox.shrink(),
                        itemBuilder: (context, index) {
                          if (paginated &&
                              index == (items.isEmpty ? 1 : items.length)) {
                            return LazyLoadFooter(
                              loading: latestLoading,
                              hasMore: hasMore,
                              failed: latestFailed,
                              onLoadMore: () => setState(() => _page++),
                              onRetry: retryPage,
                            );
                          }
                          if (items.isEmpty) {
                            return Padding(
                              padding: const EdgeInsets.all(32),
                              child: AppText(
                                _search.isEmpty
                                    ? 'Пока нет записей. Добавьте первую.'
                                    : 'По запросу ничего не найдено.',
                                textAlign: TextAlign.center,
                              ),
                            );
                          }
                          final item = items[index];
                          final actions = _actions(item);
                          return RecordCard(
                            key: ValueKey(item['id']),
                            compact:
                                _objectCalendar ||
                                _authorizations ||
                                _payments ||
                                resource.path == '/admin/cities' ||
                                resource.path == '/admin/schedules',
                            trailing: resource.path == '/admin/cities'
                                ? Icon(
                                    LucideIcons.pencil,
                                    size: 18,
                                    color: AppColors.onSurfaceVariant,
                                  )
                                : null,
                            status:
                                _payments || _authorizations || _objectCalendar
                                ? null
                                : resource.path == '/admin/schedules'
                                ? scheduleStatus(item)
                                : _recordStatus(item),
                            cover:
                                resource.path.endsWith('/objects') &&
                                    item['photo_url'] != null
                                ? EmployeePhoto(
                                    url: item['photo_url'] as String?,
                                    fallback: ColoredBox(
                                      color: AppColors.surface,
                                      child: Icon(
                                        LucideIcons.building2,
                                        color: AppColors.primary,
                                        size: 40,
                                      ),
                                    ),
                                  )
                                : null,
                            leading: resource.path == '/admin/cities'
                                ? Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.operations,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      LucideIcons.building2,
                                      color: AppColors.operationsInk,
                                    ),
                                  )
                                : resource.path == '/boss/bank-accounts'
                                ? Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.finance,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      LucideIcons.landmark,
                                      color: AppColors.executiveHeader,
                                    ),
                                  )
                                : resource.path.endsWith('/workers') ||
                                      resource.path.contains('equipment')
                                ? _recordLeading(item)
                                : null,
                            title: _authorizations
                                ? AuthorizationEmployeeTitle(
                                    name: _title(item, names),
                                    photoUrl:
                                        item['worker_photo_url'] as String?,
                                    role: item['worker_role'] as String?,
                                  )
                                : AppText(
                                    _title(item, names),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                      height: 1.35,
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                            subtitle: _objectCalendar
                                ? ObjectCalendarSummary(record: item)
                                : _authorizations
                                ? WorkAuthorizationSummary(record: item)
                                : _payments
                                ? PaymentSummary(record: item)
                                : resource.path == '/admin/cities'
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      cityTimezones['${item['timezone']}'] ??
                                          '${item['timezone'] ?? '—'}',
                                    ),
                                  )
                                : resource.path == '/boss/bank-accounts'
                                ? Text(groupedIban(item['iban']))
                                : _recordSubtitle(item, names),

                            onTap: resource.path.endsWith('/objects')
                                ? () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => ObjectDetailsScreen(
                                          workObject: item,
                                          canManage:
                                              resource.path == '/boss/objects',
                                        ),
                                      ),
                                    );
                                    if (mounted) _refresh();
                                  }
                                : resource.path == '/admin/cities'
                                ? () =>
                                      _form(item: item, title: 'Изменить город')
                                : () =>
                                      (const {
                                        '/boss/revenues',
                                        '/boss/expenses',
                                        '/boss/bank-accounts',
                                        '/boss/personal-bank-accounts',
                                        '/boss/pending-approvals',
                                        '/admin/expenses',
                                        '/admin/salary-ledger',
                                        '/admin/financial-requests',
                                        '/admin/schedules',
                                        '/admin/work-authorizations',
                                        '/admin/object-calendar',
                                      }.contains(resource.path)
                                      ? showRecordDetailsPage
                                      : showRecordDetailsSheet)(
                                        context: context,
                                        title: _title(item, names),
                                        subtitle:
                                            resource.path.endsWith(
                                                  '/revenues',
                                                ) ||
                                                resource.path.endsWith(
                                                  '/expenses',
                                                )
                                            ? null
                                            : [
                                                if (item['status'] != null)
                                                  adminValue(item['status']),
                                                if (item['employee_id'] != null)
                                                  '${item['employee_id']}',
                                                if (item['revoked_at'] != null)
                                                  'Отозвано',
                                                if (item['work_date'] != null)
                                                  adminValue(item['work_date']),
                                                if (item['amount'] != null)
                                                  '${item['amount']} ${item['currency']}',
                                                if (item['available_quantity'] !=
                                                    null)
                                                  'Доступно: ${item['available_quantity']}',
                                              ].join(' · '),
                                        builder: (sheetContext) => Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _sheetContent(item, names),
                                            if (item['evidence_url'] != null)
                                              Padding(
                                                padding: const EdgeInsets.all(
                                                  AppSpacing.md,
                                                ),
                                                child: FinanceAttachmentDownload(
                                                  path:
                                                      '${item['evidence_url']}',
                                                  label:
                                                      'Скачать доказательство',
                                                ),
                                              ),
                                          ],
                                        ),
                                        footerBuilder:
                                            actions.isEmpty &&
                                                !_busy.contains('${item['id']}')
                                            ? null
                                            : (sheetContext) => _sheetActions(
                                                sheetContext,
                                                item,
                                                actions,
                                              ),
                                      ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResourceFilterDrawer extends StatelessWidget {
  const _ResourceFilterDrawer({required this.child, required this.onClose});
  final Widget child;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Drawer(
    width: MediaQuery.sizeOf(context).width.clamp(0, 380).toDouble() * .92,
    backgroundColor: Theme.of(context).colorScheme.surface,
    child: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
            child: Row(
              children: [
                const Icon(LucideIcons.slidersHorizontal, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: AppText(
                    'Фильтры',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: tr(context, 'Закрыть'),
                  onPressed: onClose,
                  icon: const Icon(LucideIcons.x),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: child,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: FilledButton(
              onPressed: onClose,
              child: const AppText('Готово'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _AssignmentDetails extends StatelessWidget {
  const _AssignmentDetails({required this.assignment, required this.names});
  final Map<String, dynamic> assignment;
  final Map<String, String> names;

  String _name(String nameKey, String idKey, String empty) {
    final name = assignment[nameKey] ?? names['${assignment[idKey]}'];
    return name == null || '$name'.trim().isEmpty ? empty : '$name';
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppText(
          'Место работы',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        _row(
          LucideIcons.users,
          'Бригада',
          _name('brigade_name', 'brigade_id', 'Не назначена'),
        ),
        _row(
          LucideIcons.building2,
          'Объект',
          _name('object_name', 'object_id', 'Не назначен'),
        ),
        _row(
          LucideIcons.userRound,
          'Ответственный мастер',
          _name('master_name', 'master_user_id', 'Имя мастера недоступно'),
        ),
        if (assignment['effective_from'] != null)
          _row(
            LucideIcons.calendar,
            'Начало назначения',
            adminValue(assignment['effective_from']),
          ),
        if (assignment['effective_to'] != null)
          _row(
            LucideIcons.calendarCheck,
            'Окончание назначения',
            adminValue(assignment['effective_to']),
          ),
      ],
    ),
  );

  Widget _row(IconData icon, String label, String value) => Material(
    color: Colors.transparent,
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: 20, color: AppColors.primary),
      title: AppText(
        label,
        style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
      ),
      subtitle: AppText(
        value,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.onSurface,
        ),
      ),
    ),
  );
}

class _WorkDayMetric extends StatelessWidget {
  const _WorkDayMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(height: 9),
        AppText(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.onSurface,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class _WorkDayInfo extends StatelessWidget {
  const _WorkDayInfo({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: AppColors.onSurfaceVariant),
        const SizedBox(width: 10),
        SizedBox(
          width: 68,
          child: AppText(
            label,
            style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 13),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    ),
  );
}

class _AssignmentCreator extends ConsumerStatefulWidget {
  const _AssignmentCreator();
  @override
  ConsumerState<_AssignmentCreator> createState() => _AssignmentCreatorState();
}

class _AssignmentCreatorState extends ConsumerState<_AssignmentCreator> {
  String? _worker;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Назначить сотрудника')),
    body: ref
        .watch(managementListProvider('/admin/workers'))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: TextButton(
              onPressed: () =>
                  ref.invalidate(managementListProvider('/admin/workers')),
              child: const AppText('Повторить загрузку сотрудников'),
            ),
          ),
          data: (workers) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MaterialSelectField<String>(
                      isExpanded: true,
                      decoration: InputDecoration(labelText: 'Сотрудник')
                          .localized(context),
                      items: [
                        for (final worker in workers)
                          DropdownMenuItem(
                            value: '${worker['id']}',
                            child: AppText(
                              '${worker['full_name']} · ${worker['employee_id']}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) => setState(() => _worker = value),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _worker == null
                          ? null
                          : () async {
                              final saved = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AdminForm(
                                    title: 'Выберите бригаду и объект',
                                    fields:
                                        adminResources['/admin/assignments']!
                                            .fields
                                            .skip(1)
                                            .toList(),
                                    endpoint:
                                        '/admin/workers/$_worker/assignment',
                                  ),
                                ),
                              );
                              if (saved == true && context.mounted) {
                                Navigator.pop(context, true);
                              }
                            },
                      child: const AppText('Продолжить'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
  );
}
