import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/widgets/record_details_sheet.dart';
import '../auth/data/auth_repository.dart';
import 'management_repository.dart';

class SupportQueueScreen extends ConsumerStatefulWidget {
  const SupportQueueScreen({super.key});
  @override
  ConsumerState<SupportQueueScreen> createState() => _SupportQueueScreenState();
}

class _SupportQueueScreenState extends ConsumerState<SupportQueueScreen> {
  int _pages = 1;
  String? _status;
  String _query = '';
  Timer? _debounce;

  String _path(int page) => Uri(
    path: '/admin/support-tickets',
    queryParameters: {
      'limit': '25',
      'offset': '${page * 25}',
      'status': ?_status,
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

  Future<void> _open(Map<String, dynamic> row) async {
    var busy = false;
    String? error;
    await showRecordDetailsSheet(
      context: context,
      title: 'Обращение',
      subtitle: row['status'] == 'RESOLVED' ? 'Решено' : 'Открыто',
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SelectableText(
              '${row['subject'] ?? ''}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            SelectableText(
              '${row['body'] ?? ''}',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 20),
            if (row['requester_name'] != null)
              RecordDetailField(
                label: 'Автор',
                value: '${row['requester_name']}',
              ),
            RecordDetailField(
              label: 'Создано',
              value: _ticketDate(row['created_at']),
            ),
            if (row['resolved_at'] != null)
              RecordDetailField(
                label: 'Решено',
                value: _ticketDate(row['resolved_at']),
              ),
          ],
        ),
      ),
      footerBuilder: row['status'] == 'RESOLVED'
          ? null
          : (sheetContext) => StatefulBuilder(
              builder: (context, update) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (error != null)
                    AppText(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () async {
                            update(() {
                              busy = true;
                              error = null;
                            });
                            try {
                              await ref
                                  .read(apiClientProvider)
                                  .dio
                                  .post<dynamic>(
                                    '/admin/support-tickets/${row['id']}/resolve',
                                  );
                              if (!sheetContext.mounted) return;
                              Navigator.of(sheetContext).pop();
                              if (mounted) await _refresh();
                            } catch (_) {
                              if (context.mounted) {
                                update(() {
                                  busy = false;
                                  error = 'Не удалось закрыть обращение. Повторите.';
                                });
                              }
                            }
                          },
                    icon: busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.check),
                    label: const AppText('Отметить решённым'),
                  ),
                ],
              ),
            ),
    );
  }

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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppText(
                    'Обращения сотрудников',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    maxLength: 255,
                    decoration: InputDecoration(
                      hintText: tr(context, 'Поиск обращений'),
                      counterText: '',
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
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final filter in const [
                        (null, 'Все'),
                        ('OPEN', 'Открытые'),
                        ('RESOLVED', 'Решённые'),
                      ])
                        ChoiceChip(
                          label: AppText(filter.$2),
                          selected: _status == filter.$1,
                          onSelected: (_) => setState(() {
                            _status = filter.$1;
                            _pages = 1;
                          }),
                        ),
                    ],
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
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
                  error: (_, _) => SliverToBoxAdapter(
                    child: Center(
                      child: TextButton(
                        onPressed: () =>
                            ref.invalidate(managementListProvider(_path(page))),
                        child: const AppText('Повторить'),
                      ),
                    ),
                  ),
                  data: (rows) => rows.isEmpty && page == 0
                      ? const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                              child: AppText('Обращений не найдено'),
                            ),
                          ),
                        )
                      : SliverList.builder(
                          itemCount: rows.length,
                          itemBuilder: (context, index) => _TicketTile(
                            row: rows[index],
                            onTap: () => _open(rows[index]),
                          ),
                        ),
                ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    ),
  );
}

class _TicketTile extends StatelessWidget {
  const _TicketTile({required this.row, required this.onTap});
  final Map<String, dynamic> row;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resolved = row['status'] == 'RESOLVED';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      LucideIcons.headset,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${row['subject'] ?? ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (row['requester_name'] != null) ...[
                  Text(
                    '${row['requester_name']}',
                    style: theme.textTheme.labelMedium,
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  '${row['body'] ?? ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: resolved
                            ? theme.colorScheme.secondaryContainer
                            : theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: AppText(
                        resolved ? 'Решено' : 'Открыто',
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                    Text(
                      _ticketDate(row['created_at']),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _ticketDate(Object? raw) {
  final date = DateTime.tryParse('$raw')?.toLocal();
  if (date == null) return '—';
  return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}
