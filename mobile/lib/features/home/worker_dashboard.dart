import '../operations/work_screen.dart';

import 'package:dio/dio.dart';

import '../news/presentation/news_overview.dart';
import '../news/data/news_repository.dart';
import '../auth/domain/auth_user.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'dart:async';

import '../../app/theme.dart';
import '../../app/design_tokens.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/storage/account_scope.dart';
import '../../core/widgets/employee_photo.dart';
import '../auth/data/auth_repository.dart';
import '../workforce/data/workforce_repository.dart';

final workerDashboardProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
      ref.watch(accountScopeProvider);
      return (await ref
              .watch(apiClientProvider)
              .dio
              .get<Map<String, dynamic>>('/workers/me/dashboard'))
          .data!;
    });

class WorkerDashboard extends ConsumerStatefulWidget {
  const WorkerDashboard({
    required this.onWork,
    required this.onCalendar,
    required this.onPass,
    required this.onChat,
    this.onMore,
    super.key,
  });
  final VoidCallback onWork;
  final VoidCallback onCalendar;
  final VoidCallback onPass;
  final VoidCallback onChat;
  final VoidCallback? onMore;
  @override
  ConsumerState<WorkerDashboard> createState() => _WorkerDashboardState();
}

class _WorkerDashboardState extends ConsumerState<WorkerDashboard> {
  // Keep departure disabled until the server confirms the saved shift.
  bool closingShift = false;
  Timer? timer;
  int ticks = 0;
  final elapsed = Stopwatch();
  Map<String, dynamic>? synced;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted ||
          !TickerMode.valuesOf(context).enabled ||
          (WidgetsBinding.instance.lifecycleState != null &&
              WidgetsBinding.instance.lifecycleState !=
                  AppLifecycleState.resumed)) {
        return;
      }
      setState(() {});
      if (++ticks % 15 == 0) ref.invalidate(workerDashboardProvider);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    elapsed.stop();
    super.dispose();
  }

  Future<void> refresh() async {
    ref.invalidate(newsOverviewProvider);
    ref.invalidate(ownProfileProvider);
    ref.invalidate(workerDashboardProvider);
    await Future.wait([
      ref.read(ownProfileProvider.future),
      ref.read(workerDashboardProvider.future),
    ]);
  }

  Future<void> closeShift(String attendanceId) async {
    if (closingShift) return;
    setState(() => closingShift = true);
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .post<Map<String, dynamic>>(
            '/workers/me/shifts/$attendanceId/check-out',
          );
      if (!mounted) return;
      ref.invalidate(workerDashboardProvider);
      ref.invalidate(workDaysProvider);
      await ref.read(workerDashboardProvider.future);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('Уход отмечен. Смена завершена.')),
      );
    } catch (error) {
      if (!mounted) return;
      Object? code;
      if (error is DioException && error.response?.data is Map) {
        final details = (error.response!.data as Map)['error'];
        if (details is Map) code = details['code'];
      }
      ref.invalidate(workerDashboardProvider);
      final message = switch (code) {
        'shift_context_required' || 'shift_conflict' =>
          'Не удалось закрыть смену. Обратитесь к администратору.',
        'shift_not_started' => 'Приход ещё не отмечен. Покажите QR мастеру.',
        _ =>
          'Не удалось подтвердить уход. Обновите страницу и повторите попытку.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: AppText(message)));
    } finally {
      if (mounted) setState(() => closingShift = false);
    }
  }

  String hours(Object? value) {
    final number = num.tryParse('$value');
    if (number == null) return '—';
    final minutes = (number * 60).round();
    return '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(ownProfileProvider);
    final dashboard = ref.watch(workerDashboardProvider);
    if (!profile.hasValue || !dashboard.hasValue) {
      if (profile.hasError || dashboard.hasError) {
        return Center(
          child: TextButton(
            onPressed: refresh,
            child: const AppText('Қайта жүктеу'),
          ),
        );
      }
      return const Center(child: CircularProgressIndicator());
    }
    final user = profile.requireValue;
    final data = dashboard.requireValue;
    if (!identical(synced, data)) {
      synced = data;
      elapsed
        ..reset()
        ..start();
    }
    final offset = Duration(
      minutes: (data['utc_offset_minutes'] as num?)?.toInt() ?? 0,
    );
    final server = DateTime.parse(data['server_time'] as String)
        .toUtc()
        .add(elapsed.elapsed)
        .add(offset);
    final arrival = DateTime.tryParse('${data['check_in']}')
        ?.toUtc()
        .add(offset);
    final clock = arrival ?? server;
    final status = '${data['state']}';
    final (label, color, icon) = switch (status) {
      'VACATION' => ('Отпуск', AppColors.primary, LucideIcons.calendarDays),
      'SICK_LEAVE' => ('Больничный', AppColors.primary, LucideIcons.heartPulse),
      'DAY_OFF' => ('Выходной', AppColors.primary, LucideIcons.calendarDays),
      'WORKING' => ('Смена идёт', AppColors.tertiary, LucideIcons.circleCheck),
      'FINISHED' => (
        'Смена завершена',
        AppColors.onSurfaceVariant,
        LucideIcons.circleCheck,
      ),
      'SCHEDULED' => (
        'Сегодня запланирована смена',
        AppColors.primary,
        LucideIcons.calendar,
      ),
      'RECORDED' => (
        'Работа за сегодня учтена',
        AppColors.primary,
        LucideIcons.fileText,
      ),
      'ABSENT' => (
        'Отмечено отсутствие',
        AppColors.error,
        LucideIcons.circleAlert,
      ),
      _ => (
        'Смена на сегодня не назначена',
        AppColors.onSurfaceVariant,
        LucideIcons.calendar,
      ),
    };
    final city =
        const {
          'Lipetsk': 'Липецк',
          'Kursk': 'Курск',
          'Voronezh': 'Воронеж',
          'Belgorod': 'Белгород',
          'Oryol': 'Орёл',
        }[user.city] ??
        user.city;
    final initials = user.fullName
        .split(RegExp(r'\s+'))
        .where((v) => v.isNotEmpty)
        .take(2)
        .map((v) => v.characters.first)
        .join();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final time =
        '${clock.hour.toString().padLeft(2, '0')}:${clock.minute.toString().padLeft(2, '0')}';
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                'Здравствуйте,',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(user.fullName, style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.sm),
              AppText(
                'Работник',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.primary,
                ),
              ),
              if (user.brigadeName != null || city != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  [user.brigadeName, city].whereType<String>().join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: SizedBox.square(
            dimension: AppSizes.profileAvatar,
            child: EmployeePhoto(
              url: user.photoUrl,
              fallback: ColoredBox(
                color: scheme.primaryContainer,
                child: Center(
                  child: Text(
                    initials,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    final canCheckOut =
        data['can_check_out'] == true && data['attendance_id'] != null;
    final departure = RegExp(r'T(\d{2}:\d{2})')
        .firstMatch('${data['check_out']}')
        ?.group(1);
    final shift = _ShiftOverview(
      date: MaterialLocalizations.of(context)
          .formatFullDate(DateTime.parse(data['work_date'] as String)),
      time: time,
      timeLabel: arrival == null ? 'Текущее время' : 'Приход отмечен',
      stateLabel: label,
      stateIcon: icon,
      stateColor: color,
      schedule: data['absence'] is Map
          ? '${(data['absence'] as Map)['date_from']} — ${(data['absence'] as Map)['date_to']}'
          : data['shift_start'] != null && data['shift_end'] != null
          ? '${tr(context, 'По расписанию')}: ${data['shift_start'].toString().substring(0, 5)} — ${data['shift_end'].toString().substring(0, 5)}'
          : null,
      departureTime: departure,
      busy: closingShift,
      actionIcon: canCheckOut ? LucideIcons.logOut : LucideIcons.arrowUpRight,
      actionLabel: canCheckOut
          ? 'Ушёл'
          : status == 'NONE'
          ? 'Открыть расписание'
          : 'Посмотреть смену',
      onAction: canCheckOut
          ? () => closeShift('${data['attendance_id']}')
          : status == 'NONE'
          ? widget.onCalendar
          : widget.onWork,
    );
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _WorkerMetric(
                  label: 'Объём, м³',
                  value: '${num.tryParse('${data['m3']}') ?? '—'}'.replaceAll(
                    '.',
                    ',',
                  ),
                ),
              ),
              Expanded(
                child: _WorkerMetric(
                  label: 'Часы',
                  value: hours(data['attendance_hours'] ?? data['hours']),
                ),
              ),
              Expanded(
                child: _WorkerMetric(
                  label: 'План, ч',
                  value: hours(data['planned_hours']),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppText(
          'Показатели за сегодня. Приход отмечает мастер, уход — кнопкой «Ушёл».',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const NewsOverview(role: UserRole.worker),
        const SizedBox(height: AppSpacing.md),
        _WorkerLink(
          icon: LucideIcons.scanQrCode,
          label: 'Мой пропуск',
          onTap: widget.onPass,
        ),
        const SizedBox(height: AppSpacing.sm),
        _WorkerLink(
          icon: LucideIcons.messagesSquare,
          label: 'Чат',
          onTap: widget.onChat,
        ),
        if (widget.onMore != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _WorkerLink(
            icon: LucideIcons.layoutGrid,
            label: 'Все разделы',
            onTap: widget.onMore!,
          ),
        ],
      ],
    );
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSizes.navigationHeight + AppSpacing.xl,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: header,
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 760) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: shift),
                    const SizedBox(width: AppSpacing.xl),
                    Expanded(child: summary),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  shift,
                  const SizedBox(height: AppSpacing.md),
                  summary,
                ],
              );
            },
          ),
          if (dashboard.hasError || profile.hasError)
            TextButton(
              onPressed: refresh,
              child: const AppText('Не удалось обновить данные. Повторить'),
            ),
        ],
      ),
    );
  }
}

class _ShiftOverview extends StatelessWidget {
  const _ShiftOverview({
    required this.date,
    required this.time,
    required this.timeLabel,
    required this.stateLabel,
    required this.stateIcon,
    required this.stateColor,
    required this.actionLabel,
    required this.onAction,
    this.schedule,
    this.departureTime,
    this.busy = false,
    this.actionIcon = LucideIcons.arrowUpRight,
  });
  final String date;
  final String time;
  final String timeLabel;
  final String stateLabel;
  final IconData stateIcon;
  final Color stateColor;
  final String actionLabel;
  final VoidCallback onAction;
  final String? schedule;
  final String? departureTime;
  final bool busy;
  final IconData actionIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            date,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            time,
            style: theme.textTheme.displayLarge?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w600,
              letterSpacing: -2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          AppText(
            timeLabel,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurface),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(stateIcon, color: stateColor),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppText(
                  stateLabel,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          if (departureTime != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(
                  LucideIcons.logOut,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                const AppText('Уход отмечен'),
                const SizedBox(width: AppSpacing.sm),
                Text(departureTime!, style: theme.textTheme.titleSmall),
              ],
            ),
          ],
          if (schedule != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              schedule!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            key: const Key('worker_shift_action'),
            onPressed: busy ? null : onAction,
            child: Row(
              children: [
                Expanded(child: AppText(actionLabel)),
                const SizedBox(width: AppSpacing.sm),
                if (busy)
                  const SizedBox.square(
                    dimension: AppSpacing.md,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(actionIcon),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkerMetric extends StatelessWidget {
  const _WorkerMetric({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(right: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkerLink extends StatelessWidget {
  const _WorkerLink({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      padding: const EdgeInsets.all(AppSpacing.md),
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      foregroundColor: Theme.of(context).colorScheme.onSurface,
    ),
    onPressed: onTap,
    child: Row(
      children: [
        Icon(icon),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: AppText(label, style: Theme.of(context).textTheme.titleMedium),
        ),
        Icon(
          LucideIcons.arrowUpRight,
          color: Theme.of(context).colorScheme.primary,
        ),
      ],
    ),
  );
}
