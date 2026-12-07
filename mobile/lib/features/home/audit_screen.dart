import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/record_details_sheet.dart';
import 'management_repository.dart';

class AuditScreen extends ConsumerStatefulWidget {
  const AuditScreen({required this.boss, super.key});
  final bool boss;

  @override
  ConsumerState<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends ConsumerState<AuditScreen> {
  int _pages = 1;

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: (event) {
          if (event.metrics.axis == Axis.vertical &&
              event.metrics.extentAfter < 200) {
            final last = ref.read(managementListProvider(_path(_pages - 1)));
            if (last.hasValue && last.value!.length == 25) {
              setState(() => _pages++);
            }
          }
          return false;
        },
        child: RefreshIndicator(
          onRefresh: () async {
            for (var page = 0; page < _pages; page++) {
              ref.invalidate(managementListProvider(_path(page)));
            }
            setState(() => _pages = 1);
            await ref.read(managementListProvider(_path(0)).future);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: AppText(
                    widget.boss
                        ? 'Полный журнал действий'
                        : 'История ваших действий',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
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
                          onPressed: () => ref.invalidate(
                            managementListProvider(_path(page)),
                          ),
                          child: const AppText('Повторить'),
                        ),
                      ),
                      data: (rows) => rows.isEmpty && page == 0
                          ? const SliverToBoxAdapter(
                              child: Center(child: AppText('Записей пока нет')),
                            )
                          : SliverList.builder(
                              itemCount: rows.length,
                              itemBuilder: (context, index) =>
                                  _AuditEntry(row: rows[index]),
                            ),
                    ),
            ],
          ),
        ),
      );

  String _path(int page) =>
      '/${widget.boss ? 'boss' : 'admin'}/audit?limit=25&offset=${page * 25}';
}

class _AuditEntry extends StatelessWidget {
  const _AuditEntry({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final success = row['succeeded'] == true;
    final date = DateTime.tryParse('${row['created_at']}')?.toLocal();
    final stamp = date == null
        ? 'Дата не указана'
        : '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    final action = '${row['action']}';
    final icon = action.startsWith('AUTH')
        ? LucideIcons.shieldCheck
        : action.contains('SALARY') || action.startsWith('FINANCIAL')
        ? LucideIcons.wallet
        : action.startsWith('WORKER')
        ? LucideIcons.userRound
        : LucideIcons.history;
    return InkWell(
      onTap: row['old_value'] == null && row['new_value'] == null
          ? null
          : () => showRecordDetailsSheet(
              context: context,
              title: auditActionLabel(action),
              subtitle: row['actor_name'] as String?,
              builder: (_) => _AuditChanges(row: row),
            ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: theme.colorScheme.surfaceContainerHigh,
                    child: Icon(
                      icon,
                      size: 19,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          auditActionLabel(action),
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 5),
                        AppText(
                          _entityLabel('${row['entity_type']}'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppText(
                              stamp,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            Wrap(
                              spacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Icon(
                                  success
                                      ? LucideIcons.check
                                      : LucideIcons.shieldAlert,
                                  size: 13,
                                  color: success
                                      ? theme.colorScheme.secondary
                                      : theme.colorScheme.error,
                                ),
                                AppText(
                                  success ? 'Выполнено' : 'Не выполнено',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: success
                                        ? theme.colorScheme.secondary
                                        : theme.colorScheme.error,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: theme.colorScheme.outlineVariant.withValues(alpha: .5),
            ),
          ],
        ),
      ),
    );
  }
}

String auditActionLabel(String code) =>
    const {
      'DATA_CREATED': 'Созданы данные',
      'DATA_CHANGED': 'Изменены данные',
      'RATING_EVENT_REVERSED': 'Изменение рейтинга отменено',
      'PAYROLL_EXPENSE_POSTED': 'Учтены расходы по зарплате',
      'AUTH_SESSION_REVOKED': 'Выход из системы',
      'ADMINISTRATOR_CREATED': 'Администратор добавлен',
      'ADMINISTRATOR_BLOCKED': 'Администратор заблокирован',
      'ADMINISTRATOR_UNBLOCKED': 'Администратор разблокирован',
      'ADMINISTRATOR_PASSWORD_RESET': 'Пароль администратора сброшен',
      'AUTH_OTHER_SESSIONS_REVOKED': 'Завершены другие сеансы',
      'AUTH_LOGIN_SUCCEEDED': 'Вход в систему',
      'AUTH_LOGIN_FAILED': 'Неудачная попытка входа',
      'AUTH_PASSWORD_CHANGED': 'Пароль изменён',
      'AUTH_TOKEN_REFRESHED': 'Сеанс продлён',
      'AUTH_REFRESH_REUSE_DETECTED': 'Подозрительная попытка входа',
      'AUTHORIZATION_DENIED': 'Попытка действия без разрешения',
      'SALARY_CHANGE_REQUESTED': 'Запрошено изменение зарплаты',
      'SALARY_ACCOUNT_READ': 'Просмотр зарплатного счёта',
      'SALARY_ACCOUNT_UPDATED': 'Зарплатный счёт изменён',
      'SALARY_ACCOUNT_DELETED': 'Зарплатный счёт удалён',
      'WORKER_ASSIGNED': 'Назначение сотрудника изменено',
      'WORKER_CREATED': 'Работник добавлен',
      'EMPLOYEE_NUMBER_ASSIGNED': 'Номер сотрудника назначен',
      'EMPLOYEE_NUMBER_RESTORED': 'Номер сотрудника восстановлен',
      'WORKER_UPDATED': 'Данные работника изменены',
      'WORKER_ARCHIVED': 'Работник архивирован',
      'WORKER_BLOCKED': 'Работник заблокирован',
      'WORKER_UNBLOCKED': 'Работник разблокирован',
      'CITY_CREATED': 'Город добавлен',
      'CITY_UPDATED': 'Город изменён',
      'BRIGADE_CREATED': 'Бригада создана',
      'BRIGADE_UPDATED': 'Бригада изменена',
      'BRIGADE_ARCHIVED': 'Бригада архивирована',
      'OBJECT_CREATED': 'Объект создан',
      'OBJECT_UPDATED': 'Объект изменён',
      'OBJECT_ARCHIVED': 'Объект архивирован',
      'ATTENDANCE_CREATED': 'Отметка посещаемости добавлена',
      'ATTENDANCE_UPDATED': 'Посещаемость изменена',
      'ATTENDANCE_ARCHIVED': 'Отметка посещаемости архивирована',
      'FINANCIAL_REQUEST_CREATED': 'Заявка на выплату создана',
      'FINANCIAL_REQUEST_CANCELLED': 'Заявка на выплату отменена',
      'PAYROLL_CORRECTED': 'Начисление скорректировано',
      'PASS_SCANNED': 'Пропуск отсканирован',
      'WORK_DAY_CREATED': 'Рабочий день добавлен',
      'WORK_DAY_UPDATED': 'Рабочий день изменён',
      'WORK_DAY_APPROVED': 'Рабочий день подтверждён',
      'SCHEDULE_CREATED': 'Рабочая смена запланирована',
      'SCHEDULE_UPDATED': 'Расписание изменено',
    }[code] ??
    'Действие в системе';

String _entityLabel(String code) =>
    const {
      'administrator': 'Администратор',
      'auth_session': 'Учётная запись',
      'financial_request': 'Заявка на выплату',
      'worker': 'Сотрудник',
      'worker_assignment': 'Назначение сотрудника',
      'city': 'Город',
      'brigade': 'Бригада',
      'work_object': 'Объект',
      'object': 'Объект',
      'attendance': 'Посещаемость',
      'attendance_record': 'Посещаемость',
      'work_day': 'Рабочий день',
      'work_schedule': 'Расписание',
      'equipment': 'Оборудование',
      'equipment_item': 'Оборудование',
      'equipment_issue': 'Выдача оборудования',
      'tariff': 'Тариф',
      'user': 'Пользователь',
      'document': 'Документ',
      'ledger_entry': 'Начисление',
    }[code] ??
    'Система';

class _AuditChanges extends StatelessWidget {
  const _AuditChanges({required this.row});
  final Map<String, dynamic> row;
  @override
  Widget build(BuildContext context) {
    final before = Map<String, dynamic>.from(row['old_value'] as Map? ?? {});
    final after = Map<String, dynamic>.from(row['new_value'] as Map? ?? {});
    final keys = {...before.keys, ...after.keys};
    const labels = {
      'amount': 'Сумма',
      'hours': 'Часы',
      'm3': 'Объём, м³',
      'status': 'Статус',
      'reason': 'Причина',
      'work_date': 'Дата работы',
      'check_in': 'Приход',
      'check_out': 'Уход',
      'daily_earnings': 'Заработок',
      'rate_per_m3': 'Тариф',
      'full_name': 'ФИО',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (row['actor_name'] != null) Text('${row['actor_name']}'),
        if (row['actor_role'] != null) Text('Роль: ${row['actor_role']}'),
        if (row['reason'] != null) Text('Причина: ${row['reason']}'),
        for (final key in keys)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: AppText(labels[key] ?? key),
            subtitle: Text('${before[key] ?? '—'} → ${after[key] ?? '—'}'),
          ),
      ],
    );
  }
}
