import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/widgets/record_details_sheet.dart';
import '../auth/data/auth_repository.dart';
import 'admin_form.dart';
import 'admin_resources.dart';
import 'management_repository.dart';

class AdministratorsScreen extends ConsumerStatefulWidget {
  const AdministratorsScreen({super.key});
  @override
  ConsumerState<AdministratorsScreen> createState() =>
      _AdministratorsScreenState();
}

class _AdministratorsScreenState extends ConsumerState<AdministratorsScreen> {
  int _pages = 1;
  String _query = '';
  Timer? _debounce;

  String _path(int page) => Uri(
    path: '/boss/administrators',
    queryParameters: {
      'limit': '25',
      'offset': '${page * 25}',
      if (_query.isNotEmpty) 'q': _query,
    },
  ).toString();

  Future<void> _refresh() async {
    for (var page = 0; page < _pages; page++) {
      ref.invalidate(managementListProvider(_path(page)));
    }
    setState(() => _pages = 1);
    await ref.read(managementListProvider(_path(0)).future);
  }

  Future<void> _create() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const AdminForm(
          title: 'Добавить администратора',
          endpoint: '/boss/administrators',
          description: 'Новая учётная запись получит права администратора.',
          fields: [
            AdminField('full_name', 'ФИО', minLength: 1, maxLength: 255),
            AdminField('phone', 'Телефон', maxLength: 32),
            AdminField(
              'password',
              'Пароль',
              kind: AdminFieldKind.password,
              minLength: 8,
              maxLength: 128,
            ),
          ],
        ),
      ),
    );
    if (result == true && mounted) await _refresh();
  }

  Future<void> _password(Map<String, dynamic> row) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminForm(
          title: 'Сбросить пароль',
          endpoint: '/boss/administrators/${row['id']}/password',
          description:
              'После сохранения все сеансы администратора будут завершены.',
          fields: const [
            AdminField(
              'password',
              'Новый пароль',
              kind: AdminFieldKind.password,
              minLength: 8,
              maxLength: 128,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _status(Map<String, dynamic> row) async {
    final block = row['status'] != 'BLOCKED';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: AppText(
          block
              ? 'Заблокировать администратора?'
              : 'Разблокировать администратора?',
        ),
        content: Text(
          '${row['full_name']}\n${tr(context, block ? 'Текущие сеансы будут завершены.' : 'Администратор снова сможет войти в систему.')}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: AppText(block ? 'Заблокировать' : 'Разблокировать'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .put<dynamic>(
            '/boss/administrators/${row['id']}/status',
            data: {'status': block ? 'BLOCKED' : 'ACTIVE'},
          );
      if (mounted) await _refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText('Не удалось изменить доступ. Повторите.'),
          ),
        );
      }
    }
  }

  Future<void> _open(Map<String, dynamic> row) => showRecordDetailsSheet(
    context: context,
    title: 'Администратор',
    builder: (_) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${row['full_name']}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          RecordDetailField(label: 'Телефон', value: '${row['phone']}'),
          RecordDetailField(
            label: 'Статус',
            value: tr(
              context,
              row['status'] == 'BLOCKED' ? 'Заблокирован' : 'Активен',
            ),
          ),
        ],
      ),
    ),
    footerBuilder: (sheetContext) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        TextButton.icon(
          onPressed: () {
            Navigator.of(sheetContext).pop();
            _password(row);
          },
          icon: const Icon(LucideIcons.keyRound),
          label: const AppText('Сбросить пароль'),
        ),
        TextButton.icon(
          onPressed: () {
            Navigator.of(sheetContext).pop();
            _status(row);
          },
          icon: Icon(
            row['status'] == 'BLOCKED'
                ? LucideIcons.shieldCheck
                : LucideIcons.shieldOff,
          ),
          label: AppText(
            row['status'] == 'BLOCKED' ? 'Разблокировать' : 'Заблокировать',
          ),
        ),
      ],
    ),
  );

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => NotificationListener<ScrollNotification>(
    onNotification: (event) {
      if (event.metrics.axis == Axis.vertical &&
          event.metrics.extentAfter < 200) {
        final last = ref.read(managementListProvider(_path(_pages - 1)));
        if (last.hasValue && last.value!.length == 25) setState(() => _pages++);
      }
      return false;
    },
    child: RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: _create,
                    icon: const Icon(LucideIcons.userPlus),
                    label: const AppText('Добавить администратора'),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    maxLength: 255,
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: tr(context, 'Поиск администратора'),
                      prefixIcon: const Icon(LucideIcons.search),
                    ),
                    onChanged: (value) {
                      _debounce?.cancel();
                      _debounce = Timer(const Duration(milliseconds: 300), () {
                        if (mounted) {
                          setState(() {
                            _query = value.trim();
                            _pages = 1;
                          });
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
          for (var page = 0; page < _pages; page++)
            ref
                .watch(managementListProvider(_path(page)))
                .when(
                  loading: () => const SliverToBoxAdapter(
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => SliverToBoxAdapter(
                    child: TextButton(
                      onPressed: () =>
                          ref.invalidate(managementListProvider(_path(page))),
                      child: const AppText('Повторить'),
                    ),
                  ),
                  data: (rows) => rows.isEmpty && page == 0
                      ? const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                              child: AppText('Администраторы не найдены'),
                            ),
                          ),
                        )
                      : SliverList.builder(
                          itemCount: rows.length,
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final name = '${row['full_name']}';
                            final initials = name
                                .trim()
                                .split(RegExp(r'\s+'))
                                .where((v) => v.isNotEmpty)
                                .take(2)
                                .map((v) => v.characters.first)
                                .join();
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 6,
                              ),
                              leading: CircleAvatar(
                                child: Text(initials.toUpperCase()),
                              ),
                              title: Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${row['phone']}'),
                                  AppText(
                                    row['status'] == 'BLOCKED'
                                        ? 'Заблокирован'
                                        : 'Активен',
                                  ),
                                ],
                              ),
                              onTap: () => _open(row),
                            );
                          },
                        ),
                ),
        ],
      ),
    ),
  );
}
