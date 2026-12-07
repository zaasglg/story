import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/date_time_format.dart';
import '../../core/localization/localized_widgets.dart';
import '../auth/data/auth_repository.dart';
import 'management_repository.dart';

class BossNotesScreen extends ConsumerStatefulWidget {
  const BossNotesScreen({super.key});
  @override
  ConsumerState<BossNotesScreen> createState() => _BossNotesScreenState();
}

class _BossNotesScreenState extends ConsumerState<BossNotesScreen> {
  String search = '';
  int pages = 1;
  Timer? debounce;
  String path(int index) => Uri(
    path: '/boss/notes',
    queryParameters: {'q': search, 'limit': '25', 'offset': '${index * 25}'},
  ).toString();
  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  void refresh() {
    for (var i = 0; i < pages; i++) {
      ref.invalidate(managementListProvider(path(i)));
    }
  }

  Future<void> edit([Map<String, dynamic>? note]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => _NoteEditor(note: note)),
    );
    if (saved == true && mounted) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final results = [
      for (var i = 0; i < pages; i++)
        ref.watch(managementListProvider(path(i))),
    ];
    final notes = [for (final result in results) ...?result.value];
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      floatingActionButton: FloatingActionButton(
        heroTag: 'boss_notes_compose',
        backgroundColor: AppColors.finance,
        foregroundColor: AppColors.executiveHeader,
        tooltip: 'Новая заметка',
        onPressed: edit,
        child: const Icon(LucideIcons.squarePen),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Поиск заметок',
                prefixIcon: Icon(LucideIcons.search),
              ),
              onChanged: (value) {
                debounce?.cancel();
                debounce = Timer(const Duration(milliseconds: 300), () {
                  if (mounted) {
                    setState(() {
                      search = value;
                      pages = 1;
                    });
                  }
                });
              },
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                refresh();
                await ref.read(managementListProvider(path(0)).future);
              },
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xxl * 2,
                ),
                itemCount: notes.length + 1,
                itemBuilder: (context, index) {
                  if (index == notes.length) {
                    if (results.any((value) => value.isLoading)) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (results.any((value) => value.hasError)) {
                      return TextButton(
                        onPressed: refresh,
                        child: const AppText(
                          'Не удалось загрузить заметки. Повторить',
                        ),
                      );
                    }
                    if (notes.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          children: [
                            Icon(
                              LucideIcons.notebookPen,
                              size: AppSpacing.xxl,
                              color: AppColors.notesAccent,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AppText(
                              search.isEmpty
                                  ? 'Пока нет заметок'
                                  : 'Ничего не найдено',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            const AppText(
                              'Личные записи, идеи и планы. Видны только вам.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }
                    if (results.last.value!.length == 25) {
                      return TextButton(
                        onPressed: () => setState(() => pages++),
                        child: const AppText('Показать ещё'),
                      );
                    }
                    return const SizedBox.shrink();
                  }
                  final note = notes[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Material(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        key: ValueKey('note_${note['id']}'),
                        title: Text(
                          '${note['title']}'.trim().isEmpty
                              ? 'Без названия'
                              : '${note['title']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${note['body']}'.trim().isEmpty
                                  ? 'Нет дополнительного текста'
                                  : '${note['body']}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              formatDateTimeValue(note['updated_at']),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        trailing: note['pinned'] == true
                            ? Icon(LucideIcons.pin, color: AppColors.finance)
                            : null,
                        onTap: () => edit(note),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteEditor extends ConsumerStatefulWidget {
  const _NoteEditor({this.note});
  final Map<String, dynamic>? note;
  @override
  ConsumerState<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends ConsumerState<_NoteEditor> {
  late final title = TextEditingController(
    text: widget.note?['title'] as String? ?? '',
  );
  late final body = TextEditingController(
    text: widget.note?['body'] as String? ?? '',
  );
  late bool pinned = widget.note?['pinned'] == true;
  bool saving = false;
  bool leaving = false;
  String? error;
  bool get changed =>
      title.text != (widget.note?['title'] ?? '') ||
      body.text != (widget.note?['body'] ?? '') ||
      pinned != (widget.note?['pinned'] == true);

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving) return;
    if (!changed ||
        widget.note == null &&
            title.text.trim().isEmpty &&
            body.text.trim().isEmpty) {
      setState(() => leaving = true);
      Navigator.pop(context);
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final data = {
        'title': title.text,
        'body': body.text,
        'pinned': pinned,
        if (widget.note != null) 'revision': widget.note!['revision'],
      };
      final dio = ref.read(apiClientProvider).dio;
      if (widget.note == null) {
        await dio.post('/boss/notes', data: data);
      } else {
        await dio.put('/boss/notes/${widget.note!['id']}', data: data);
      }
      if (mounted) {
        setState(() => leaving = true);
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is DioException && e.response?.statusCode == 409
              ? 'Заметка изменена на другом устройстве. Скопируйте текст и откройте её заново.'
              : 'Не удалось сохранить. Текст остаётся в редакторе.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> remove() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Удалить заметку?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const AppText('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => saving = true);
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .delete('/boss/notes/${widget.note!['id']}');
      if (mounted) {
        setState(() => leaving = true);
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Не удалось удалить заметку';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: leaving,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) save();
    },
    child: Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
        title: const AppText('Заметка'),
        actions: [
          IconButton(
            tooltip: pinned ? 'Открепить' : 'Закрепить',
            onPressed: saving ? null : () => setState(() => pinned = !pinned),
            icon: Icon(
              pinned ? LucideIcons.pinOff : LucideIcons.pin,
              color: AppColors.notesAccent,
            ),
          ),
          if (widget.note != null)
            IconButton(
              tooltip: 'Удалить',
              onPressed: saving ? null : remove,
              icon: const Icon(LucideIcons.trash2),
            ),
          TextButton(
            onPressed: saving ? null : save,
            style: TextButton.styleFrom(foregroundColor: AppColors.notesAccent),
            child: const AppText('Готово'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (error != null)
              AppText(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (saving) const LinearProgressIndicator(),
            TextField(
              key: const Key('note_title'),
              enabled: !saving,
              controller: title,
              maxLength: 255,
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
              decoration: const InputDecoration(
                hintText: 'Название',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                counterText: '',
              ),
              textCapitalization: TextCapitalization.sentences,
            ),
            TextField(
              key: const Key('note_body'),
              enabled: !saving,
              controller: body,
              maxLength: 50000,
              minLines: 14,
              maxLines: null,
              decoration: const InputDecoration(
                hintText: 'Начните писать…',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                counterText: '',
              ),
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
      ),
    ),
  );
}
