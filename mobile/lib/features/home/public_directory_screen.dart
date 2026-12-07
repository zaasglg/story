import '../../core/widgets/material_select_field.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/employee_photo.dart';
import '../../core/widgets/record_details_sheet.dart';
import '../auth/data/auth_repository.dart';
import 'admin_form.dart';
import 'admin_resources.dart';
import 'management_repository.dart';

const contactFields = [
  AdminField('name', 'Имя', maxLength: 255),
  AdminField('position', 'Должность', maxLength: 128),
  AdminField('department', 'Подразделение', required: false, maxLength: 128),
  AdminField('phone', 'Телефон', maxLength: 64),
  AdminField(
    'additional_phone',
    'Дополнительный телефон',
    required: false,
    maxLength: 64,
  ),
  AdminField('email', 'Email', required: false, maxLength: 255),
  AdminField(
    'responsibilities',
    'Обязанности',
    required: false,
    maxLength: 2000,
  ),
  AdminField('active', 'Активен', choices: ['true', 'false'], initial: 'true'),
];

/// Explicitly public directory. It never loads the private worker endpoint.
class PublicDirectoryScreen extends ConsumerStatefulWidget {
  const PublicDirectoryScreen({
    this.contacts = false,
    this.manage = false,
    super.key,
  });
  final bool contacts;
  final bool manage;
  @override
  ConsumerState<PublicDirectoryScreen> createState() =>
      _PublicDirectoryScreenState();
}

class _PublicDirectoryScreenState extends ConsumerState<PublicDirectoryScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _items = <Map<String, dynamic>>[];
  final _filters = <String, String>{};
  Timer? _debounce;
  int _generation = 0;
  int? _next = 0;
  bool _loading = false;
  String? _error;
  String get _path =>
      widget.contacts ? '/organization/contacts' : '/directory/workers';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.extentAfter < 240) {
        unawaited(_load());
      }
    });
    unawaited(_load());
  }

  Future<void> _load({bool reset = false}) async {
    if (!reset && (_loading || _next == null)) return;
    if (reset) {
      _generation++;
      _next = 0;
      _items.clear();
    }
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await ref
          .read(apiClientProvider)
          .dio
          .get<dynamic>(
            _path,
            queryParameters: {
              'q': _search.text.trim(),
              'offset': _next,
              'limit': 25,
              ..._filters,
            },
          );
      if (!mounted || generation != _generation) return;
      final body = response.data;
      final page =
          (widget.contacts ? body as List : (body as Map)['items'] as List)
              .cast<Map<String, dynamic>>();
      setState(() {
        _items.addAll(page);
        _next = widget.contacts
            ? (page.length == 25 ? _items.length : null)
            : (body as Map)['next_offset'] as int?;
      });
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _error = adminError(error));
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _edit([Map<String, dynamic>? item]) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AdminForm(
          title: item == null ? 'Добавить контакт' : 'Изменить контакт',
          fields: contactFields,
          endpoint: item == null ? _path : '$_path/${item['id']}',
          method: item == null ? 'POST' : 'PUT',
          initial: item ?? const {},
        ),
      ),
    );
    if (mounted) await _load(reset: true);
  }

  Future<void> _archive(Map<String, dynamic> item) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Архивировать контакт?'),
        content: Text('${item['name']}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Архивировать'),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .delete<dynamic>('$_path/${item['id']}');
      if (mounted) await _load(reset: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(adminError(error))));
      }
    }
  }

  Future<void> _filter() async {
    try {
      final response = await ref
          .read(apiClientProvider)
          .dio
          .get<Map<String, dynamic>>('/directory/workers/options');
      if (!mounted) return;
      final draft = Map<String, String>.from(_filters);
      await showGeneralDialog<void>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: true,
        barrierLabel: 'Закрыть фильтры',
        pageBuilder: (context, _, _) => Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Drawer(
            child: SafeArea(
              child: StatefulBuilder(
                builder: (context, update) => ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text('Фильтры'),
                    for (final group in const {
                      'city_id': 'Город',
                      'brigade_id': 'Бригада',
                      'position': 'Должность',
                    }.entries)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: MaterialSelectField<String>(
                          initialValue: draft[group.key],
                          isExpanded: true,
                          decoration: InputDecoration(labelText: group.value),
                          items: [
                            const DropdownMenuItem<String>(
                              value: '',
                              child: Text('Все'),
                            ),
                            for (final option
                                in response.data![group.key] as List)
                              DropdownMenuItem<String>(
                                value: '${option['value']}',
                                child: Text(
                                  '${option['label']}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (value) => update(() {
                            if (value == null || value.isEmpty) {
                              draft.remove(group.key);
                            } else {
                              draft[group.key] = value;
                            }
                          }),
                        ),
                      ),
                    TextButton(
                      onPressed: () => update(draft.clear),
                      child: const Text('Сбросить'),
                    ),
                    FilledButton(
                      onPressed: () {
                        _filters
                          ..clear()
                          ..addAll(draft);
                        Navigator.pop(context);
                      },
                      child: const Text('Применить'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      if (mounted) await _load(reset: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(adminError(error))));
      }
    }
  }

  void _details(Map<String, dynamic> item) {
    unawaited(
      showRecordDetailsSheet(
        context: context,
        title: '${item[widget.contacts ? 'name' : 'full_name']}',
        builder: (_) => widget.contacts
            ? _ContactDetails(item: item)
            : _PublicWorkerDetails(id: '${item['id']}'),
        footerBuilder: widget.contacts && widget.manage
            ? (context) => Row(
                children: [
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      unawaited(_edit(item));
                    },
                    icon: const Icon(LucideIcons.pencil),
                    label: const Text('Изменить'),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      unawaited(_archive(item));
                    },
                    icon: const Icon(LucideIcons.archive),
                    label: const Text('Архивировать'),
                  ),
                ],
              )
            : null,
      ),
    );
  }

  @override
  void dispose() {
    _generation++;
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: widget.contacts && widget.manage
        ? FloatingActionButton.extended(
            onPressed: () => _edit(),
            icon: const Icon(LucideIcons.plus),
            label: const Text('Добавить'),
          )
        : null,
    body: RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverToBoxAdapter(
              child: TextField(
                controller: _search,
                key: const Key('public_directory_search'),
                decoration: InputDecoration(
                  hintText: widget.contacts
                      ? 'Имя или должность'
                      : 'Поиск сотрудника',
                  prefixIcon: const Icon(LucideIcons.search),
                  suffixIcon: widget.contacts
                      ? null
                      : IconButton(
                          tooltip: 'Фильтры',
                          onPressed: _filter,
                          icon: const Icon(LucideIcons.slidersHorizontal),
                        ),
                ),
                onChanged: (_) {
                  _debounce?.cancel();
                  _debounce = Timer(
                    const Duration(milliseconds: 300),
                    () => _load(reset: true),
                  );
                },
              ),
            ),
          ),
          SliverList.builder(
            itemCount: _items.length,
            itemBuilder: (context, index) {
              final item = _items[index];
              final name = '${item[widget.contacts ? 'name' : 'full_name']}';
              return ListTile(
                key: ValueKey(item['id']),
                onTap: () => _details(item),
                leading: CircleAvatar(
                  child: ClipOval(
                    child: SizedBox.square(
                      dimension: 40,
                      child: EmployeePhoto(
                        url: item['photo_url'] as String?,
                        fallback: Center(
                          child: Text(
                            name.isEmpty ? '?' : name.characters.first,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                title: Text(name),
                subtitle: Text(
                  [
                    item['position'],
                    item[widget.contacts ? 'department' : 'city'],
                    item['brigade_name'],
                    if (!widget.contacts) directoryStatus(item['work_status']),
                  ].whereType<String>().join(' · '),
                ),
                trailing: widget.contacts
                    ? Text(item['active'] == true ? 'Активен' : 'Неактивен')
                    : Text('★ ${item['rating']}'),
              );
            },
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              child: Column(
                children: [
                  if (_loading) const LinearProgressIndicator(),
                  if (_error != null) ...[
                    Text(_error!),
                    TextButton(
                      onPressed: () => _load(),
                      child: const Text('Повторить'),
                    ),
                  ],
                  if (!_loading && _error == null && _items.isEmpty)
                    const Text('Записей пока нет'),
                  if (!_loading && _next != null && _items.isNotEmpty)
                    TextButton(
                      onPressed: () => _load(),
                      child: const Text('Загрузить ещё'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ContactDetails extends StatelessWidget {
  const _ContactDetails({required this.item});
  final Map<String, dynamic> item;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final field in contactFields.where((f) => f.key != 'name'))
        if (item[field.key] != null && '${item[field.key]}'.isNotEmpty)
          ListTile(
            title: Text(field.label),
            subtitle: Text('${item[field.key]}'),
          ),
    ],
  );
}

class _PublicWorkerDetails extends ConsumerWidget {
  const _PublicWorkerDetails({required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(managementRecordProvider('/directory/workers/$id'))
      .when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) => Text(adminError(error)),
        data: (item) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              title: Text('${item['position']}'),
              subtitle: Text(
                '${item['city'] ?? ''} · ${item['brigade_name'] ?? ''}',
              ),
            ),
            ListTile(
              title: const Text('Рейтинг'),
              trailing: Text('${item['rating']}'),
            ),
            ListTile(
              title: const Text('Рабочий статус'),
              trailing: Text(directoryStatus(item['work_status'])),
            ),
            ListTile(
              title: const Text('Завершённые смены / часы'),
              subtitle: Text('${item['shifts']} / ${item['hours']}'),
            ),
            const ListTile(title: Text('История рейтинга')),
            for (final event in item['rating_history'] as List)
              ListTile(
                title: Text('${event['reason']}'),
                subtitle: Text('${event['event_date']} · ${event['delta']}'),
                trailing: event['rating_before'] == null
                    ? const Text('Историческое событие')
                    : Text(
                        '${event['rating_before']} → ${event['rating_after']}',
                      ),
              ),
            const ListTile(title: Text('Поощрения')),
            for (final event in item['bonus_history'] as List)
              ListTile(
                title: Text('${event['label']}'),
                subtitle: Text('${event['period']}'),
              ),
          ],
        ),
      );
}

String directoryStatus(dynamic status) =>
    const {
      'ACTIVE': 'Активен',
      'BLOCKED': 'Неактивен',
      'WORKING': 'На объекте',
      'OFF_DUTY': 'Вне смены',
      'VACATION': 'Отпуск',
      'SICK_LEAVE': 'Больничный',
      'DAY_OFF': 'Выходной',
      'FINISHED': 'Смена закрыта',
    }[status] ??
    'Статус не указан';
