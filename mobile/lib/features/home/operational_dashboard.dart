import '../news/presentation/news_overview.dart';
import '../news/data/news_repository.dart';
import '../auth/domain/auth_user.dart';
import '../operations/attendance_updates.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

import '../../core/localization/date_time_format.dart';
import '../../app/design_tokens.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/localization/work_duration.dart';
import 'dashboard_charts.dart';
import 'management_repository.dart';

class OperationalDashboard extends ConsumerStatefulWidget {
  const OperationalDashboard({
    required this.onOpen,
    this.isBoss = false,
    this.embedded = false,
    super.key,
  });
  final bool isBoss;
  final bool embedded;
  final ValueChanged<String> onOpen;
  @override
  ConsumerState<OperationalDashboard> createState() =>
      _OperationalDashboardState();
}

class _OperationalDashboardState extends ConsumerState<OperationalDashboard> {
  int _days = 30;
  Timer? _timer;
  String get _path =>
      '/${widget.isBoss ? 'boss' : 'admin'}/dashboard?days=$_days';

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted &&
          TickerMode.valuesOf(context).enabled &&
          ModalRoute.of(context)?.isCurrent == true &&
          (WidgetsBinding.instance.lifecycleState == null ||
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed) &&
          !ref.read(managementRecordProvider(_path)).isLoading) {
        ref.invalidate(managementRecordProvider(_path));
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(newsOverviewProvider);
    ref.invalidate(managementRecordProvider(_path));
    try {
      await ref.read(managementRecordProvider(_path).future);
    } catch (_) {
      // A failed refresh is shown explicitly in the report body.
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(attendanceUpdatesProvider);
    final report = ref.watch(managementRecordProvider(_path));
    final children = <Widget>[
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  'Работа в цифрах',
                  style: widget.isBoss
                      ? Theme.of(context).textTheme.titleMedium
                      : Theme.of(context).textTheme.titleLarge,
                ),
                if (!widget.isBoss) ...[
                  const SizedBox(height: 4),
                  AppText(
                    'Смены, люди и результат',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: tr(context, 'Обновить'),
            onPressed: report.isLoading ? null : _refresh,
            icon: const Icon(LucideIcons.refreshCw, size: 20),
          ),
        ],
      ),
      SizedBox(height: widget.isBoss ? 0 : 16),
      Align(
        alignment: Alignment.centerLeft,
        child: SegmentedButton<int>(
          style: ButtonStyle(
            minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
            side: const WidgetStatePropertyAll(BorderSide.none),
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? AppColors.navigation
                  : AppColors.surfaceContainerLow,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? AppColors.onNavigation
                  : AppColors.onSurfaceVariant,
            ),
          ),
          selected: {_days},
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 7, label: AppText('7 дней')),
            ButtonSegment(value: 30, label: AppText('30 дней')),
          ],
          onSelectionChanged: (value) => setState(() => _days = value.first),
        ),
      ),
      SizedBox(height: widget.isBoss ? 8 : 20),
      report.when(
        skipError: false,
        data: (data) => _ReportBody(
          key: ValueKey(_path),
          data: data,
          isBoss: widget.isBoss,
          onOpen: widget.onOpen,
        ),
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Column(
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              AppText('Загружаем отчёт'),
            ],
          ),
        ),
        error: (_, _) => Card.filled(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Icon(LucideIcons.cloudOff, size: 28),
                const SizedBox(height: 12),
                const AppText('Не удалось загрузить отчёт'),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _refresh,
                  child: const AppText('Повторить'),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      NewsOverview(role: widget.isBoss ? UserRole.boss : UserRole.admin),
      if (!widget.isBoss) ...[
        const SizedBox(height: 24),
        const AppText(
          'Быстрые действия',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final action in [
              ('Сотрудники', LucideIcons.users, '/admin/workers'),
              ('Табель', LucideIcons.clock, '/admin/attendance'),
              ('Рабочие дни', LucideIcons.briefcase, '/admin/work-days'),
            ])
              ActionChip(
                avatar: Icon(action.$2, size: 18),
                label: AppText(action.$1),
                onPressed: () => widget.onOpen(action.$3),
              ),
          ],
        ),
      ],
    ];
    if (widget.embedded) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.operations,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.operations,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({
    required this.data,
    required this.onOpen,
    required this.isBoss,
    super.key,
  });
  final bool isBoss;
  final Map<String, dynamic> data;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final totals = Map<String, dynamic>.from(data['totals'] as Map);
    final daily = (data['daily'] as List).cast<Map<String, dynamic>>();
    final objects = (data['objects'] as List).cast<Map<String, dynamic>>();
    final generated = DateTime.tryParse('${data['generated_at']}')?.toLocal();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${formatObjectDateTime(data['date_from'])} — ${formatObjectDateTime(data['date_to'])}',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 6),
        if (!isBoss)
          AppText('Активных сотрудников: ${data['active_workers'] ?? 0}'),
        const SizedBox(height: 16),
        _MetricCards(
          isBoss: isBoss,
          totals: totals,
          activeObjects: data['active_objects'] as int? ?? 0,
          onOpen: onOpen,
        ),
        if (isBoss)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => onOpen('/boss/objects'),
              icon: const Icon(LucideIcons.building2, size: 18),
              label: AppText('Объекты: ${data['active_objects'] ?? 0}'),
            ),
          ),
        SizedBox(height: isBoss ? 0 : 20),
        if (isBoss)
          Material(
            color: Colors.transparent,
            child: ExpansionTile(
              key: const Key('boss_operations_details'),
              tilePadding: EdgeInsets.zero,
              title: const AppText('Смены, люди и результат'),
              children: [
                AppText('Активных сотрудников: ${data['active_workers'] ?? 0}'),
                const SizedBox(height: 16),
                AppText(
                  'Часы — по отметкам прихода и ухода. Объём — только по подтверждённым рабочим дням.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                AppText(
                  'Границы периода — по московскому времени. Сводка обновляется каждые 30 секунд.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (generated != null) ...[
                  const SizedBox(height: 6),
                  AppText(
                    'Обновлено: ${generated.hour.toString().padLeft(2, '0')}:${generated.minute.toString().padLeft(2, '0')}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                LayoutBuilder(
                  builder: (context, constraints) {
                    final children = [
                      _ReportCard(child: DailyWorkChart(days: daily)),
                      _ReportCard(
                        child: TodayAttendanceChart(
                          today: Map<String, dynamic>.from(
                            data['today'] as Map,
                          ),
                        ),
                      ),
                      _ObjectReport(
                        objects: objects,
                        onOpen: () =>
                            onOpen(isBoss ? '/boss/objects' : '/admin/objects'),
                      ),
                    ];
                    if (constraints.maxWidth < 760) {
                      return Column(
                        children: [
                          children[0],
                          const SizedBox(height: 16),
                          children[1],
                          const SizedBox(height: 16),
                          children[2],
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: children[0]),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: Column(
                            children: [
                              children[1],
                              const SizedBox(height: 16),
                              children[2],
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final children = [
                _ReportCard(child: DailyWorkChart(days: daily)),
                _ReportCard(
                  child: TodayAttendanceChart(
                    today: Map<String, dynamic>.from(data['today'] as Map),
                  ),
                ),
                _ObjectReport(
                  objects: objects,
                  onOpen: () =>
                      onOpen(isBoss ? '/boss/objects' : '/admin/objects'),
                ),
              ];
              if (constraints.maxWidth < 760) {
                return Column(
                  children: [
                    children[0],
                    const SizedBox(height: 16),
                    children[1],
                    const SizedBox(height: 16),
                    children[2],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: children[0]),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        children[1],
                        const SizedBox(height: 16),
                        children[2],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        if ((data['needs_correction'] as num? ?? 0) > 0) ...[
          const SizedBox(height: 16),
          _ReportCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  LucideIcons.clockAlert,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 10),
                AppText(
                  'Проверить незакрытые смены: ${data['needs_correction']}',
                ),
                const SizedBox(height: 8),
                const AppText(
                  'Незакрытые смены старше суток не включены в рабочее время отчёта.',
                ),
                if (!isBoss)
                  TextButton(
                    onPressed: () => onOpen('/admin/attendance'),
                    child: const AppText('Открыть табель'),
                  ),
              ],
            ),
          ),
        ],
        if (!isBoss) ...[
          const SizedBox(height: 16),
          AppText(
            'Часы — по отметкам прихода и ухода. Объём — только по подтверждённым рабочим дням.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          AppText(
            'Границы периода — по московскому времени. Сводка обновляется каждые 30 секунд.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (generated != null) ...[
            const SizedBox(height: 6),
            AppText(
              'Обновлено: ${generated.hour.toString().padLeft(2, '0')}:${generated.minute.toString().padLeft(2, '0')}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ],
    );
  }
}

class _MetricCards extends StatelessWidget {
  const _MetricCards({
    required this.isBoss,
    required this.totals,
    required this.activeObjects,
    required this.onOpen,
  });
  final bool isBoss;
  final Map<String, dynamic> totals;
  final int activeObjects;
  final ValueChanged<String> onOpen;
  @override
  Widget build(BuildContext context) {
    final metrics = [
      (
        'Рабочее время',
        workDuration(null, minutes: totals['worked_minutes']),
        LucideIcons.clock,
        '/admin/attendance',
      ),
      (
        'Выходов на смену',
        '${totals['arrived'] ?? 0}',
        LucideIcons.logIn,
        '/admin/attendance',
      ),
      (
        'Объём принят',
        '${(num.tryParse('${totals['approved_volume_m3']}') ?? 0).toStringAsFixed(2)} м³',
        LucideIcons.box,
        '/admin/work-days',
      ),
      (
        'Активных объектов',
        '$activeObjects',
        LucideIcons.building2,
        '/admin/objects',
      ),
    ];
    if (isBoss) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final enlarged = MediaQuery.textScalerOf(context).scale(16) > 22;
          final columns = enlarged || constraints.maxWidth < 280 ? 1 : 3;
          final width =
              (constraints.maxWidth - (columns - 1) * AppSpacing.sm) / columns;
          return Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final metric in metrics.take(3))
                Container(
                  width: width,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: columns == 1
                              ? 0
                              : MediaQuery.textScalerOf(context).scale(12) *
                                    2.8,
                        ),
                        child: AppText(
                          metric.$1,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: AppColors.operationsInk),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: columns == 1
                              ? 0
                              : MediaQuery.textScalerOf(context).scale(16) *
                                    2.8,
                        ),
                        child: AppText(
                          metric.$2,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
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
          );
        },
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 600;
        final enlarged = MediaQuery.textScalerOf(context).scale(16) > 22;
        final columns = enlarged
            ? 1
            : narrow
            ? 2
            : 4;
        final featuredWidth = columns == 4
            ? constraints.maxWidth * .34
            : (constraints.maxWidth - (columns - 1) * AppSpacing.md) / columns;
        final otherWidth = columns == 4
            ? (constraints.maxWidth - featuredWidth - AppSpacing.md * 3) / 3
            : featuredWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [
                for (var i = 0; i < (columns == 2 ? 2 : metrics.length); i++)
                  SizedBox(
                    width: i == 0 ? featuredWidth : otherWidth,
                    child: _OperationalMetric(
                      label: metrics[i].$1,
                      value: metrics[i].$2,
                      icon: metrics[i].$3,
                      featured: i == 0,
                      onTap: isBoss && i < 3
                          ? null
                          : () => onOpen(
                              isBoss ? '/boss/objects' : metrics[i].$4,
                            ),
                    ),
                  ),
              ],
            ),
            if (columns == 2) ...[
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final metric in metrics.skip(2))
                    TextButton.icon(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      icon: Icon(metric.$3, size: 18),
                      label: AppText(
                        metric.$4 == '/admin/work-days'
                            ? 'Принято: ${metric.$2}'
                            : 'Объекты: ${metric.$2}',
                      ),
                      onPressed: isBoss && metric.$4.endsWith('work-days')
                          ? null
                          : () => onOpen(isBoss ? '/boss/objects' : metric.$4),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _OperationalMetric extends StatelessWidget {
  const _OperationalMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.featured,
    this.onTap,
  });
  final String label;
  final String value;
  final IconData icon;
  final bool featured;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          constraints: const BoxConstraints(minHeight: 120),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 20, color: scheme.primary),
                  const Spacer(),
                  if (onTap != null)
                    Icon(
                      LucideIcons.arrowUpRight,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: AppText(
                  value,
                  style:
                      (featured
                              ? theme.textTheme.headlineLarge
                              : theme.textTheme.headlineSmall)
                          ?.copyWith(
                            color: scheme.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppText(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: child,
  );
}

class _ObjectReport extends StatelessWidget {
  const _ObjectReport({required this.objects, required this.onOpen});
  final List<Map<String, dynamic>> objects;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) {
    final visible = objects
        .where(
          (row) =>
              (row['worked_minutes'] as num? ?? 0) > 0 ||
              (row['arrived'] as num? ?? 0) > 0 ||
              (num.tryParse('${row['approved_volume_m3']}') ?? 0) > 0,
        )
        .take(5)
        .toList();
    final max = visible.fold<num>(
      0,
      (v, row) => (row['worked_minutes'] as num? ?? 0) > v
          ? row['worked_minutes'] as num
          : v,
    );
    return _ReportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: AppText(
                  'По объектам',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: tr(context, 'Все объекты'),
                onPressed: onOpen,
                icon: const Icon(LucideIcons.arrowUpRight, size: 20),
              ),
            ],
          ),
          if (visible.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: AppText('За период нет работ по объектам'),
            ),
          for (final object in visible)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${object['name']}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  AppText(
                    workDuration(null, minutes: object['worked_minutes']),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: max == 0
                        ? 0
                        : ((object['worked_minutes'] as num? ?? 0) / max).clamp(
                            0,
                            1,
                          ),
                  ),
                  const SizedBox(height: 6),
                  AppText(
                    'Выходов: ${object['arrived']} · Объём: ${object['approved_volume_m3']} м³',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
