import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/storage/account_scope.dart';
import '../../core/widgets/material_select_field.dart';
import '../auth/data/auth_repository.dart';
import '../home/management_repository.dart';
import '../home/worker_dashboard.dart';
import '../workforce/data/workforce_repository.dart';
import 'attendance_screen.dart';
import 'work_screen.dart';

const absenceLabels = {
  'VACATION': 'Отпуск',
  'SICK_LEAVE': 'Больничный',
  'DAY_OFF': 'Выходной',
};

final employeeAbsencesProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, workerId) async {
      ref.watch(accountScopeProvider);
      final response = await ref
          .watch(apiClientProvider)
          .dio
          .get<List<dynamic>>('/admin/workers/$workerId/absences');
      return response.data!.cast<Map<String, dynamic>>();
    });

String absenceError(Object error) {
  Object? code;
  if (error is DioException && error.response?.data is Map) {
    final data = error.response!.data as Map;
    final details = data['error'];
    if (details is Map) {
      code = details['code'];
    }
  }
  return switch (code) {
    'absence_overlap' =>
      'На эти даты уже назначено отсутствие. Измените существующий период.',
    'absence_attendance_conflict' =>
      'В выбранном периоде есть отметки прихода. Сначала проверьте табель.',
    'absence_open_shift' => 'Сначала завершите открытую смену сотрудника.',
    _ => 'Не удалось сохранить изменения. Повторите попытку.',
  };
}

void invalidateAbsenceViews(WidgetRef ref, String workerId) {
  ref.invalidate(employeeAbsencesProvider(workerId));
  ref.invalidate(attendancePageProvider);
  ref.invalidate(managementRecordProvider);
  ref.invalidate(managementListProvider);
  ref.invalidate(managementPageProvider);
  ref.invalidate(ownProfileProvider);
  ref.invalidate(masterTeamProvider);
  ref.invalidate(ownBrigadeProvider);
  ref.invalidate(publicWorkersProvider);
  ref.invalidate(workerDashboardProvider);
  ref.invalidate(workDaysProvider);
}

class EmployeeAbsencesScreen extends ConsumerWidget {
  const EmployeeAbsencesScreen({
    required this.workerId,
    required this.workerName,
    required this.initialDate,
    super.key,
  });
  final String workerId;
  final String workerName;
  final DateTime initialDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final periods = ref.watch(employeeAbsencesProvider(workerId));
    Future<void> edit([Map<String, dynamic>? period]) =>
        Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => _AbsenceEditor(
              workerId: workerId,
              workerName: workerName,
              initialDate: initialDate,
              period: period,
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const AppText('Отпуск и отдых')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('absence_add'),
        onPressed: () => edit(),
        icon: const Icon(LucideIcons.plus),
        label: const AppText('Добавить период'),
      ),
      body: periods.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(employeeAbsencesProvider(workerId)),
            child: const AppText('Не удалось загрузить периоды. Повторить'),
          ),
        ),
        data: (items) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSizes.navigationHeight + AppSpacing.xl,
          ),
          children: [
            Text(workerName, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            const AppText(
              'Назначьте отпуск, больничный или выходной. Даты начала и окончания включаются в период.',
            ),
            const SizedBox(height: AppSpacing.lg),
            if (items.isEmpty) const AppText('Периоды отсутствия не назначены'),
            for (final item in items)
              Card(
                child: ListTile(
                  key: ValueKey('absence_period_${item['id']}'),
                  leading: const Icon(LucideIcons.calendarDays),
                  title: AppText(
                    absenceLabels[item['kind']] ?? '${item['kind']}',
                  ),
                  subtitle: Text(
                    '${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(item['date_from'] as String))} — ${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(item['date_to'] as String))}${item['comment'] == null || item['comment'] == '' ? '' : '\n${item['comment']}'}',
                  ),
                  trailing: const Icon(LucideIcons.pencil),
                  onTap: () => edit(item),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AbsenceEditor extends ConsumerStatefulWidget {
  const _AbsenceEditor({
    required this.workerId,
    required this.workerName,
    required this.initialDate,
    this.period,
  });
  final String workerId;
  final String workerName;
  final DateTime initialDate;
  final Map<String, dynamic>? period;
  @override
  ConsumerState<_AbsenceEditor> createState() => _AbsenceEditorState();
}

class _AbsenceEditorState extends ConsumerState<_AbsenceEditor> {
  late String kind;
  late DateTimeRange range;
  late final TextEditingController comment;
  bool saving = false;
  String? error;
  @override
  void initState() {
    super.initState();
    kind = widget.period?['kind'] as String? ?? 'VACATION';
    range = DateTimeRange(
      start:
          DateTime.tryParse('${widget.period?['date_from']}') ??
          widget.initialDate,
      end:
          DateTime.tryParse('${widget.period?['date_to']}') ??
          widget.initialDate,
    );
    comment = TextEditingController(
      text: widget.period?['comment'] as String? ?? '',
    );
  }

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  Future<void> save({bool cancel = false}) async {
    if (saving) return;
    if (cancel) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const AppText('Отменить период отсутствия?'),
          content: const AppText(
            'В табеле снова будут отображаться фактические отметки и расписание.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const AppText('Назад'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const AppText('Отменить период'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final dio = ref.read(apiClientProvider).dio;
      final path = '/admin/workers/${widget.workerId}/absences';
      final data = {
        'kind': kind,
        'date_from': range.start.toIso8601String().substring(0, 10),
        'date_to': range.end.toIso8601String().substring(0, 10),
        'comment': comment.text.trim().isEmpty ? null : comment.text.trim(),
      };
      if (cancel) {
        await dio.delete<void>("$path/${widget.period!['id']}");
      } else if (widget.period != null) {
        await dio.put<dynamic>("$path/${widget.period!['id']}", data: data);
      } else {
        await dio.post<dynamic>(path, data: data);
      }
      if (!mounted) return;
      invalidateAbsenceViews(ref, widget.workerId);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = absenceError(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final local = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: AppText(
          widget.period == null ? 'Добавить период' : 'Изменить период',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(
            widget.workerName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.lg),
          MaterialSelectField<String>(
            key: const Key('absence_kind'),
            initialValue: kind,
            decoration: const InputDecoration(labelText: 'Тип отсутствия'),
            items: [
              for (final item in absenceLabels.entries)
                DropdownMenuItem(value: item.key, child: AppText(item.value)),
            ],
            onChanged: saving ? null : (value) => setState(() => kind = value!),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            key: const Key('absence_dates'),
            onPressed: saving
                ? null
                : () async {
                    final selected = await showDateRangePicker(
                      context: context,
                      initialDateRange: range,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (selected != null && mounted) {
                      setState(() => range = selected);
                    }
                  },
            icon: const Icon(LucideIcons.calendarDays),
            label: Text(
              '${local.formatMediumDate(range.start)} — ${local.formatMediumDate(range.end)}',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: const Key('absence_comment'),
            controller: comment,
            enabled: !saving,
            maxLength: 1000,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Комментарий (необязательно)',
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: AppText(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          FilledButton.icon(
            key: const Key('absence_save'),
            onPressed: saving ? null : () => save(),
            icon: saving
                ? const SizedBox.square(
                    dimension: AppSpacing.md,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.check),
            label: const AppText('Сохранить'),
          ),
          if (widget.period != null) ...[
            const SizedBox(height: AppSpacing.md),
            TextButton(
              key: const Key('absence_cancel'),
              onPressed: saving ? null : () => save(cancel: true),
              child: const AppText('Отменить период'),
            ),
          ],
        ],
      ),
    );
  }
}
