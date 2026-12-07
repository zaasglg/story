import 'attendance_day_details.dart';
import 'employee_absences_screen.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/employee_photo.dart';
import '../../core/widgets/record_details_sheet.dart';
import '../home/admin_resource_screen.dart';
import '../home/admin_resources.dart';
import 'attendance_screen.dart';
import 'attendance_updates.dart';
import '../../core/widgets/lazy_load_footer.dart';
import '../../core/widgets/material_select_field.dart';
import '../home/management_repository.dart';

class AttendanceDayScreen extends ConsumerStatefulWidget {
  const AttendanceDayScreen({super.key});
  @override
  ConsumerState<AttendanceDayScreen> createState() =>
      _AttendanceDayScreenState();
}

class _AttendanceDayScreenState extends ConsumerState<AttendanceDayScreen> {
  DateTime day = DateTime.now();
  String search = '';
  int limit = 25;
  Timer? debounce;
  Timer? poll;
  bool filters = false;
  String? city;
  String? object;
  String get path => Uri(
    path: '/admin/attendance-summary',
    queryParameters: {
      'work_date':
          '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}',
      'q': search,
      'limit': '25',
      'offset': '0',
      'city_id': ?city,
      'object_id': ?object,
    },
  ).toString();
  @override
  void initState() {
    super.initState();
    poll = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted &&
          TickerMode.valuesOf(context).enabled &&
          ModalRoute.of(context)?.isCurrent == true &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        for (var i = 0; i < limit ~/ 25; i++) {
          final provider = attendancePageProvider(lazyPagePath(path, i));
          if (!ref.read(provider).isLoading) ref.invalidate(provider);
        }
      }
    });
  }

  @override
  void dispose() {
    debounce?.cancel();
    poll?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    for (var i = 0; i < limit ~/ 25; i++) {
      ref.invalidate(attendancePageProvider(lazyPagePath(path, i)));
    }
    try {
      await ref.read(attendancePageProvider(path).future);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(attendanceUpdatesProvider);
    final pages = [
      for (var i = 0; i < limit ~/ 25; i++)
        ref.watch(attendancePageProvider(lazyPagePath(path, i))),
    ];
    final result = pages.first;
    final data = result.asData?.value;
    final rows = mergeLazyRecords(
      pages.map(
        (page) => (page.asData?.value['items'] as List? ?? [])
            .cast<Map<String, dynamic>>(),
      ),
    );
    final total = (data?['total'] as num?)?.toInt() ?? 0;
    final arrived = (data?['arrived'] as num?)?.toInt() ?? 0;
    final onLeave = (data?['on_leave'] as num?)?.toInt() ?? 0;
    final colors = Theme.of(context).colorScheme;
    final cities = ref.watch(managementListProvider('/admin/cities'));
    final objects = ref.watch(managementListProvider('/admin/objects'));
    return Material(
      color: colors.surfaceContainerLowest,
      child: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('attendance_previous_day'),
                    onPressed: () => setState(() {
                      day = DateTime(day.year, day.month, day.day - 1);
                      limit = 25;
                    }),
                    icon: const Icon(LucideIcons.chevronLeft),
                  ),
                  Expanded(
                    child: TextButton(
                      key: const Key('attendance_choose_day'),
                      onPressed: () async {
                        final selected = await showDatePicker(
                          context: context,
                          initialDate: day,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (selected != null && mounted) {
                          setState(() {
                            day = selected;
                            limit = 25;
                          });
                        }
                      },
                      child: Text(
                        MaterialLocalizations.of(context).formatMediumDate(day),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('attendance_next_day'),
                    onPressed: () => setState(() {
                      day = DateTime(day.year, day.month, day.day + 1);
                      limit = 25;
                    }),
                    icon: const Icon(LucideIcons.chevronRight),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                for (final metric in [
                  ('Всего', total, colors.primaryContainer, colors.primary),
                  (
                    'Пришли',
                    arrived,
                    AppColors.successContainer,
                    AppColors.success,
                  ),
                  (
                    'Не пришли',
                    (total - arrived - onLeave).clamp(0, total),
                    colors.errorContainer,
                    colors.error,
                  ),
                ]) ...[
                  if (metric.$1 != 'Всего')
                    const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                        horizontal: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: metric.$3,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Column(
                        children: [
                          AppText(
                            metric.$1,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: metric.$4),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            data == null ? '—' : '${metric.$2}',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: metric.$4,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            // Keep approved absences visible even when their counts are zero.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final metric in [
                  ('Больничный', 'SICK_LEAVE', colors.tertiary),
                  ('На отдыхе', 'DAY_OFF', colors.secondary),
                  ('В отпуске', 'VACATION', colors.primary),
                ]) ...[
                  if (metric.$2 != 'SICK_LEAVE')
                    const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Container(
                      key: ValueKey('attendance_count_${metric.$2}'),
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                        horizontal: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: metric.$3.withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Column(
                        children: [
                          AppText(
                            metric.$1,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: metric.$3),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            data == null
                                ? '—'
                                : '${(data['counts'] as Map?)?[metric.$2] ?? 0}',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: metric.$3,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('attendance_search'),
              decoration: const InputDecoration(
                hintText: 'Имя сотрудника',
                prefixIcon: Icon(LucideIcons.search),
              ),
              onChanged: (value) {
                debounce?.cancel();
                debounce = Timer(const Duration(milliseconds: 300), () {
                  if (mounted) {
                    setState(() {
                      search = value.trim();
                      limit = 25;
                    });
                  }
                });
              },
            ),
            Row(
              children: [
                Expanded(
                  child: AppText(
                    'Время прихода · по часовому поясу объекта',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
                IconButton(
                  onPressed: refresh,
                  tooltip: 'Обновить',
                  icon: const Icon(LucideIcons.refreshCw, size: AppSpacing.md),
                ),
                IconButton(
                  tooltip: 'Фильтры',
                  onPressed: () => setState(() => filters = !filters),
                  icon: const Icon(
                    LucideIcons.slidersHorizontal,
                    size: AppSpacing.md,
                  ),
                ),
                IconButton(
                  key: const Key('attendance_manual'),
                  tooltip: 'Ручные отметки',
                  onPressed: () async {
                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => Scaffold(
                          appBar: AppBar(
                            title: const AppText('Ручные отметки'),
                          ),
                          body: AdminResourceScreen(
                            resource: adminResources['/admin/attendance']!,
                          ),
                        ),
                      ),
                    );
                    if (mounted) await refresh();
                  },
                  icon: const Icon(LucideIcons.pencil, size: AppSpacing.md),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AppText(
                'Нажмите на статус, чтобы назначить отпуск, больничный или выходной.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ),
            if (filters) ...[
              MaterialSelectField<String>(
                key: ValueKey('attendance_city:$city'),
                initialValue: city ?? '',
                decoration: const InputDecoration(labelText: 'Город'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: AppText('Все города'),
                  ),
                  for (final row
                      in cities.asData?.value ?? <Map<String, dynamic>>[])
                    DropdownMenuItem(
                      value: '${row['id']}',
                      child: Text('${row['name']}'),
                    ),
                ],
                onChanged: (value) => setState(() {
                  city = value == '' ? null : value;
                  object = null;
                  limit = 25;
                }),
              ),
              const SizedBox(height: AppSpacing.sm),
              MaterialSelectField<String>(
                key: ValueKey('attendance_object:$city:$object'),
                initialValue: object ?? '',
                decoration: const InputDecoration(labelText: 'Объект'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: AppText('Все объекты'),
                  ),
                  for (final row
                      in objects.asData?.value ?? <Map<String, dynamic>>[])
                    if (city == null || row['city_id'] == city)
                      DropdownMenuItem(
                        value: '${row['id']}',
                        child: Text('${row['name']}'),
                      ),
                ],
                onChanged: (value) => setState(() {
                  object = value == '' ? null : value;
                  limit = 25;
                }),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (pages.any((page) => !page.hasValue && page.isLoading))
              const LinearProgressIndicator(),
            if (pages.any((page) => page.hasError))
              TextButton(
                onPressed: refresh,
                child: const AppText(
                  'Не удалось загрузить посещаемость. Повторить',
                ),
              ),
            if (data != null && rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: AppText('На выбранный день сотрудники не найдены'),
              ),
            for (final row in rows)
              _DayAttendanceRow(row: row, day: day, onChanged: refresh),
            if (rows.length < total)
              TextButton(
                onPressed: pages.any((page) => page.isLoading)
                    ? null
                    : () => setState(() => limit += 25),
                child: const AppText('Показать ещё'),
              ),
          ],
        ),
      ),
    );
  }
}

class _DayAttendanceRow extends StatelessWidget {
  const _DayAttendanceRow({
    required this.row,
    required this.day,
    required this.onChanged,
  });
  final Map<String, dynamic> row;
  final DateTime day;
  final Future<void> Function() onChanged;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final name = '${row['worker_name'] ?? '—'}';
    final arrived = row['check_in'] != null;
    final leave = absenceLabels['${row['state']}'];
    final statusLabel = leave ?? (arrived ? 'Пришёл' : 'Не пришёл');
    final statusColor = leave != null
        ? colors.primary
        : arrived
        ? AppColors.success
        : colors.error;
    Future<void> editAbsence() async {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => EmployeeAbsencesScreen(
            workerId: '${row['worker_user_id']}',
            workerName: name,
            initialDate: day,
          ),
        ),
      );
      if (context.mounted) await onChanged();
    }

    final time = row['check_in'] == null
        ? '—'
        : RegExp(r'T(\d{2}:\d{2})')
                  .firstMatch('${row['check_in']}')
                  ?.group(1) ??
              '—';
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          leading: SizedBox.square(
            dimension: AppSizes.touchTarget,
            child: ClipOval(
              child: EmployeePhoto(
                url: row['photo_url'] as String?,
                fallback: ColoredBox(
                  color: colors.primaryContainer,
                  child: Center(
                    child: Text(name.characters.first.toUpperCase()),
                  ),
                ),
              ),
            ),
          ),
          title: Text(name, style: Theme.of(context).textTheme.titleSmall),
          subtitle: Text(
            [
              if (row['brigade_name'] != null) '${row['brigade_name']}',
              if (row['city_name'] != null) '${row['city_name']}',
              if (row['brigade_name'] == null && row['city_name'] == null)
                '${row['object_name'] ?? 'Объект не указан'}',
            ].join(' · '),
          ),
          trailing: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              InkWell(
                onTap: editAbsence,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: Container(
                  key: ValueKey('attendance_status_${row['worker_user_id']}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        leave != null
                            ? LucideIcons.calendarDays
                            : arrived
                            ? LucideIcons.circleCheck
                            : LucideIcons.clock,
                        size: 15,
                        color: statusColor,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      AppText(
                        statusLabel,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (arrived) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  time,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ],
          ),
          onTap: () => showRecordDetailsPage(
            context: context,
            title: name,
            builder: (_) =>
                AttendanceDayDetails(row: row, onManageAbsence: editAbsence),
          ),
        ),
        Divider(
          height: 1,
          indent: AppSizes.touchTarget + AppSpacing.md,
          color: colors.outlineVariant.withValues(alpha: .4),
        ),
      ],
    );
  }
}
