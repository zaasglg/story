import '../news/presentation/news_overview.dart';
import '../news/data/news_repository.dart';
import '../auth/domain/auth_user.dart';
import '../../core/widgets/material_select_field.dart';
import 'attendance_updates.dart';
import '../../app/theme.dart';
import '../../core/widgets/lazy_load_footer.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/date_time_format.dart';
import '../../core/localization/work_duration.dart';
import 'attendance_summary.dart';
import 'attendance_employee_card.dart';
import '../../app/design_tokens.dart';
import '../../core/storage/account_scope.dart';
import '../../core/widgets/record_details_sheet.dart';
import '../auth/data/auth_repository.dart';
import '../home/management_repository.dart';

final attendancePageProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, path) async {
      ref.watch(accountScopeProvider);
      return (await ref
              .watch(apiClientProvider)
              .dio
              .get<Map<String, dynamic>>(path))
          .data!;
    });

String attendanceState(Object? value) => switch (value) {
  'WORKING' => 'На работе',
  'FINISHED' => 'Ушёл',
  'ABSENT' => 'Не вышел',
  'NOT_ARRIVED' => 'Ещё не пришёл',
  'VACATION' => 'Отпуск',
  'SICK_LEAVE' => 'Больничный',
  'DAY_OFF' => 'Выходной',
  'EXCUSED' => 'Уважительная причина',
  'UNSCHEDULED' => 'Без расписания',
  _ => 'Нет отметок',
};

// Preserve the object's wall clock rather than converting it to the phone's zone.
String attendanceTime(Object? value) => formatObjectDateTime(value);

String attendanceDuration(Object? value) => workDuration(value);

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({
    this.admin = false,
    this.master = false,
    this.onScan,
    this.onDirectory,
    super.key,
  }) : assert(!(admin && master));
  final bool admin;
  final bool master;
  final VoidCallback? onScan;
  final VoidCallback? onDirectory;
  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  DateTime _day = DateTime.now();
  String? _city;
  String? _object;
  int _page = 0;
  static const _pageSize = 25;
  Timer? _timer;

  bool get _summary => widget.admin || widget.master;

  String get _path => Uri(
    path: widget.master
        ? '/master/attendance-summary'
        : widget.admin
        ? '/admin/attendance-summary'
        : '/workers/me/attendance-history',
    queryParameters: {
      'limit': '$_pageSize',
      'offset': '0',
      if (widget.admin)
        'work_date':
            '${_day.year}-${_day.month.toString().padLeft(2, '0')}-${_day.day.toString().padLeft(2, '0')}',
      if (widget.admin && _city != null) 'city_id': _city!,
      if (widget.admin && _object != null) 'object_id': _object!,
    },
  ).toString();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(Duration(seconds: _summary ? 5 : 15), (_) {
      if (mounted &&
          TickerMode.valuesOf(context).enabled &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          List.generate(_page + 1, (i) => i).every(
            (i) => !ref
                .read(attendancePageProvider(lazyPagePath(_path, i)))
                .isLoading,
          )) {
        for (var i = 0; i <= _page; i++) {
          ref.invalidate(attendancePageProvider(lazyPagePath(_path, i)));
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (widget.master) ref.invalidate(newsOverviewProvider);
    for (var i = 0; i <= _page; i++) {
      ref.invalidate(attendancePageProvider(lazyPagePath(_path, i)));
    }
    setState(() => _page = 0);
    try {
      await ref.read(attendancePageProvider(_path).future);
    } catch (_) {
      // The provider renders the error and retry action.
    }
  }

  Future<void> _chooseDate() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (day != null && mounted) {
      setState(() {
        _day = day;
        _page = 0;
      });
    }
  }

  Widget _filter(
    String label,
    String? selected,
    List<Map<String, dynamic>> values,
    ValueChanged<String?> onChanged,
  ) => SizedBox(
    width: 260,
    child: MaterialSelectField<String>(
      key: ValueKey('$label:$selected:${values.length}'),
      initialValue: values.any((row) => row['id'] == selected)
          ? selected
          : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        DropdownMenuItem(value: null, child: AppText('Все: $label')),
        for (final value in values)
          DropdownMenuItem(
            value: '${value['id']}',
            child: AppText('${value['name']}'),
          ),
      ],
      onChanged: onChanged,
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (widget.admin) ref.watch(attendanceUpdatesProvider);
    final pages = [
      for (var i = 0; i <= _page; i++)
        ref.watch(attendancePageProvider(lazyPagePath(_path, i))),
    ];
    final page = pages.first.whenData(
      (first) => {
        ...first,
        'items': mergeLazyRecords(
          pages.map(
            (page) => (page.value?['items'] as List? ?? [])
                .cast<Map<String, dynamic>>(),
          ),
        ),
      },
    );
    final last = pages.last;
    final latestRows = last.asData?.value['items'] as List?;
    final hasMore =
        latestRows == null ||
        (latestRows.isNotEmpty &&
            _page * _pageSize + latestRows.length <
                (pages.first.asData?.value['total'] as int? ?? 0));
    final cities = widget.admin
        ? ref.watch(managementListProvider('/admin/cities'))
        : null;
    final objects = widget.admin
        ? ref.watch(managementListProvider('/admin/objects'))
        : null;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        key: ValueKey(_path),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (widget.master)
            const SliverPadding(
              padding: EdgeInsets.all(AppSpacing.md),
              sliver: SliverToBoxAdapter(
                child: NewsOverview(role: UserRole.master),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      AppText(
                        widget.master
                            ? 'Моя бригада сегодня'
                            : widget.admin
                            ? 'Сводка посещаемости'
                            : 'История смен',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      IconButton(
                        onPressed: _refresh,
                        tooltip: 'Обновить',
                        icon: const Icon(LucideIcons.refreshCw),
                      ),
                    ],
                  ),
                  AppText(
                    _summary
                        ? 'Обновляется каждые 5 секунд. Отсутствие определяется по расписанию после окончания смены.'
                        : 'Время указано по часовому поясу объекта. История обновляется каждые 15 секунд.',
                  ),
                  const SizedBox(height: 16),
                  if (widget.master) ...[
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        if (widget.onScan != null && !widget.master)
                          FilledButton.icon(
                            onPressed: widget.onScan,
                            icon: const Icon(LucideIcons.scanQrCode),
                            label: const AppText('Сканировать QR'),
                          ),
                        if (widget.onDirectory != null)
                          FilledButton.icon(
                            onPressed: widget.onDirectory,
                            icon: const Icon(LucideIcons.users),
                            label: const AppText('Состав бригады'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (widget.admin) ...[
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _chooseDate,
                          icon: const Icon(LucideIcons.calendar),
                          label: AppText(
                            attendanceTime(
                              '${_day.year}-${_day.month.toString().padLeft(2, '0')}-${_day.day.toString().padLeft(2, '0')}',
                            ),
                          ),
                        ),
                        _filter(
                          'Город',
                          _city,
                          cities?.asData?.value ?? [],
                          (value) => setState(() {
                            _city = value;
                            _object = null;
                            _page = 0;
                          }),
                        ),
                        _filter(
                          'Объект',
                          _object,
                          (objects?.asData?.value ?? [])
                              .where(
                                (row) =>
                                    _city == null || row['city_id'] == _city,
                              )
                              .toList(),
                          (value) => setState(() {
                            _object = value;
                            _page = 0;
                          }),
                        ),
                      ],
                    ),
                    if (cities?.hasError == true || objects?.hasError == true)
                      TextButton(
                        onPressed: () {
                          ref.invalidate(
                            managementListProvider('/admin/cities'),
                          );
                          ref.invalidate(
                            managementListProvider('/admin/objects'),
                          );
                        },
                        child: const AppText(
                          'Не удалось загрузить фильтры. Повторить',
                        ),
                      ),
                    const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ),
          page.when(
            skipError: false,
            data: (data) {
              final rows = (data['items'] as List).cast<Map<String, dynamic>>();
              return SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  widget.master
                      ? AppSizes.navigationHeight + AppSpacing.xl
                      : AppSpacing.md,
                ),
                sliver: SliverList.builder(
                  itemCount: rows.length + 2,
                  itemBuilder: (context, index) {
                    if (index == rows.length + 1) {
                      return LazyLoadFooter(
                        loading: pages.any((page) => page.isLoading),
                        hasMore: hasMore,
                        failed: pages.any((page) => page.hasError),
                        onLoadMore: () => setState(() => _page++),
                        onRetry: () {
                          for (var i = 0; i <= _page; i++) {
                            if (pages[i].hasError) {
                              ref.invalidate(
                                attendancePageProvider(lazyPagePath(_path, i)),
                              );
                            }
                          }
                        },
                      );
                    }
                    if (index > 0) {
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: widget.master ? AppSpacing.sm : 0,
                        ),
                        child: _AttendanceRow(
                          row: rows[index - 1],
                          admin: _summary,
                          master: widget.master,
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_summary) ...[
                          AttendanceSummary(data: data, compact: widget.master),
                          const SizedBox(height: 16),
                        ],
                        if (rows.isEmpty)
                          Padding(
                            padding: EdgeInsets.all(24),
                            child: AppText(
                              widget.master
                                  ? 'В вашей бригаде пока нет назначенных работников'
                                  : 'Записей пока нет',
                            ),
                          ),
                      ],
                    );
                  },
                ),
              );
            },
            error: (_, _) => SliverToBoxAdapter(
              child: TextButton(
                onPressed: _refresh,
                child: const AppText('Не удалось обновить данные. Повторить'),
              ),
            ),
            loading: () => const SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceRow extends StatelessWidget {
  const _AttendanceRow({
    required this.row,
    required this.admin,
    this.master = false,
  });
  final Map<String, dynamic> row;
  final bool admin;
  final bool master;
  @override
  Widget build(BuildContext context) {
    final events = (row['events'] as List? ?? []).cast<Map<String, dynamic>>();
    final title = admin
        ? '${row['worker_name']}'
        : attendanceTime(row['work_date']);
    return Material(
      color: master ? AppColors.surfaceContainerLow : AppColors.surface,
      borderRadius: master ? BorderRadius.circular(AppRadius.lg) : null,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        title: master
            ? AttendanceEmployeeContent(
                row: row,
                status: attendanceState(row['state']),
              )
            : AppText(title),
        trailing: const Icon(LucideIcons.chevronRight, size: 20),
        subtitle: master
            ? null
            : AppText(
                '${attendanceState(row['state'])} • ${workDuration(row['hours'], minutes: row['worked_minutes'])}\n${row['object_name'] ?? 'Объект не указан'}${master ? '\n${row['brigade_name'] ?? 'Бригада не указана'}\nПриход: ${attendanceTime(row['check_in'])} • Уход: ${attendanceTime(row['check_out'])}' : ''}',
              ),
        onTap: () => showRecordDetailsSheet(
          context: context,
          title: title,
          subtitle:
              '${attendanceState(row['state'])} • ${workDuration(row['hours'], minutes: row['worked_minutes'])}\n${row['object_name'] ?? 'Объект не указан'}',
          builder: (context) => Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RecordDetailField(
                  label: 'Дата смены',
                  value: attendanceTime(row['work_date']),
                ),
                if (master)
                  AppText(
                    row['scheduled'] == true
                        ? 'По расписанию: ${formatTemporalValue(row['shift_start'])}–${formatTemporalValue(row['shift_end'])}'
                        : 'Смена не назначена',
                  ),
                if (row['needs_correction'] == true)
                  const AppText(
                    'Незакрытая смена требует проверки администратором.',
                  ),
                RecordDetailField(
                  label: 'Бригада',
                  value: '${row['brigade_name'] ?? '—'}',
                ),
                RecordDetailField(
                  label: 'Приход',
                  value: attendanceTime(row['check_in']),
                ),
                RecordDetailField(
                  label: 'Уход',
                  value: attendanceTime(row['check_out']),
                ),
                RecordDetailField(
                  label: 'Часовой пояс',
                  value: '${row['timezone'] ?? '—'}',
                ),
                const SizedBox(height: 12),
                if (events.isEmpty && !master)
                  const AppText(
                    'QR-отметок нет. Запись внесена вручную или смена ещё не началась.',
                  ),
                for (final event in events)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          '${event['action'] == 'CHECK_IN' ? 'Приход' : 'Уход'}: ${attendanceTime(event['recorded_at'])}',
                        ),
                        AppText('Отметил: ${event['actor_name']}'),
                        AppText(
                          '${event['brigade_name']} • ${event['object_name']}',
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
