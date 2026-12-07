import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../core/localization/date_time_format.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/widgets/lazy_record_list.dart';
import '../../core/widgets/material_month_selector.dart';
import 'work_screen.dart';

class ScheduleCalendar extends ConsumerStatefulWidget {
  const ScheduleCalendar({required this.path, this.initialDate, super.key});
  final String path;
  final DateTime? initialDate;
  @override
  ConsumerState<ScheduleCalendar> createState() => _ScheduleCalendarState();
}

class _ScheduleCalendarState extends ConsumerState<ScheduleCalendar> {
  late DateTime selected;
  @override
  void initState() {
    super.initState();
    selected = widget.initialDate ?? DateTime.now();
  }

  void _month(DateTime month) {
    final last = DateTime(month.year, month.month + 1, 0).day;
    setState(
      () => selected = DateTime(
        month.year,
        month.month,
        selected.day > last ? last : selected.day,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = workDaysProvider(widget.path);
    return ref
        .watch(provider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: FilledButton(
              onPressed: () => ref.invalidate(provider),
              child: const AppText('Қайта жүктеу'),
            ),
          ),
          data: (schedules) {
            final shifts =
                schedules
                    .where((row) => row['work_date'] == _dayKey(selected))
                    .toList()
                  ..sort(
                    (a, b) =>
                        '${a['shift_start']}'.compareTo('${b['shift_start']}'),
                  );
            final days = schedules.map((row) => '${row['work_date']}').toSet();
            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(provider);
                await ref.read(provider.future);
              },
              child: LazyRecordList(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.md),
                header: [
                  Row(
                    children: [
                      Expanded(
                        child: AppText(
                          'Расписание',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            setState(() => selected = DateTime.now()),
                        child: const AppText('Сегодня'),
                      ),
                    ],
                  ),
                  _MonthPanel(
                    selected: selected,
                    days: days,
                    onMonth: _month,
                    onDay: (value) => setState(() => selected = value),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    MaterialLocalizations.of(context).formatFullDate(selected),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (shifts.isEmpty) const _NoShifts(),
                ],
                footer: const [SizedBox(height: AppSpacing.lg)],
                itemCount: shifts.length,
                itemBuilder: (context, index) =>
                    _ShiftCard(shift: shifts[index]),
              ),
            );
          },
        );
  }
}

class _MonthPanel extends StatelessWidget {
  const _MonthPanel({
    required this.selected,
    required this.days,
    required this.onMonth,
    required this.onDay,
  });
  final DateTime selected;
  final Set<String> days;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<DateTime> onDay;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = DateTime(selected.year, selected.month);
    final total = DateTime(selected.year, selected.month + 1, 0).day;
    final offset = first.weekday - 1;
    final weeks = (offset + total + 6) ~/ 7;
    final today = _dayKey(DateTime.now());
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          MaterialMonthSelector(value: selected, onChanged: onMonth),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              children: [
                Row(
                  children: [
                    for (final label in const [
                      'Пн',
                      'Вт',
                      'Ср',
                      'Чт',
                      'Пт',
                      'Сб',
                      'Вс',
                    ])
                      Expanded(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                            ),
                            child: AppText(
                              label,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                for (var week = 0; week < weeks; week++)
                  Row(
                    children: [
                      for (var weekday = 0; weekday < 7; weekday++)
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              final number = week * 7 + weekday - offset + 1;
                              if (number < 1 || number > total) {
                                return const SizedBox(
                                  height: AppSizes.calendarDayExtent,
                                );
                              }
                              final date = DateTime(
                                selected.year,
                                selected.month,
                                number,
                              );
                              return _CalendarDay(
                                date: date,
                                selected: number == selected.day,
                                today: _dayKey(date) == today,
                                hasShift: days.contains(_dayKey(date)),
                                onTap: () => onDay(date),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      LucideIcons.calendarDays,
                      size: AppSpacing.md,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: AppText(
                        'Отмечены дни со сменами',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay({
    required this.date,
    required this.selected,
    required this.today,
    required this.hasShift,
    required this.onTap,
  });
  final DateTime date;
  final bool selected;
  final bool today;
  final bool hasShift;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = selected
        ? theme.colorScheme.onPrimary
        : theme.colorScheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      onTap: onTap,
      label:
          '${MaterialLocalizations.of(context).formatFullDate(date)}${hasShift ? ', ${tr(context, 'Есть смена')}' : ''}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs / 2),
          child: Material(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.surfaceContainerLowest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: today && !selected
                  ? BorderSide(color: theme.colorScheme.primary)
                  : BorderSide.none,
            ),
            child: InkWell(
              key: ValueKey('calendar-day-${_dayKey(date)}'),
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: SizedBox(
                height:
                    AppSizes.calendarDayExtent +
                    MediaQuery.textScalerOf(context).scale(20) -
                    20,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${date.day}',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: foreground,
                        fontWeight: selected || today
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Container(
                      key: hasShift
                          ? ValueKey('shift-dot-${_dayKey(date)}')
                          : null,
                      width: AppSpacing.xs,
                      height: AppSpacing.xs,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hasShift
                            ? (selected
                                  ? foreground
                                  : theme.colorScheme.primary)
                            : Colors.transparent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShiftCard extends StatelessWidget {
  const _ShiftCard({required this.shift});
  final Map<String, dynamic> shift;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(LucideIcons.building2, color: theme.colorScheme.primary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${shift['object_name'] ?? '—'}',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Icon(
                LucideIcons.clock,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  const {
                        'VACATION': 'Отпуск',
                        'SICK_LEAVE': 'Больничный',
                        'DAY_OFF': 'Выходной',
                      }[shift['absence_kind']] ??
                      (shift['is_working_day'] == false
                          ? 'Нерабочий день объекта'
                          : '${formatTemporalValue(shift['shift_start'])} — ${formatTemporalValue(shift['shift_end'])}'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          if (shift['worker_name'] != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text('${shift['worker_name']}', style: theme.textTheme.bodyMedium),
          ],
          if (shift['brigade_name'] != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${shift['brigade_name']}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NoShifts extends StatelessWidget {
  const _NoShifts();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      children: [
        Icon(
          LucideIcons.calendarCheck,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: AppSpacing.sm),
        const AppText('На этот день смен нет', textAlign: TextAlign.center),
      ],
    ),
  );
}

String _dayKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
