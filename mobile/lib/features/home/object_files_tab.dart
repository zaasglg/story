import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../auth/data/auth_repository.dart';
import 'admin_form.dart';
import 'management_repository.dart';

class ObjectFilesTab extends ConsumerStatefulWidget {
  const ObjectFilesTab({required this.objectId, super.key});
  final String objectId;

  @override
  ConsumerState<ObjectFilesTab> createState() => _ObjectFilesTabState();
}

class _ObjectFilesTabState extends ConsumerState<ObjectFilesTab> {
  final List<Map<String, dynamic>> trail = [];
  bool busy = false;
  String? error;
  String search = '';
  String sort = 'name';
  String get base => '/boss/objects/${widget.objectId}/files';
  String? get parent => trail.isEmpty ? null : '${trail.last['id']}';
  String get path =>
      Uri(path: base, queryParameters: {'parent_id': ?parent}).toString();

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
      if (mounted) ref.invalidate(managementListProvider);
    } catch (e) {
      if (mounted) {
        setState(() => error = e is StateError ? e.message : adminError(e));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<String?> nameDialog(String title, [String initial = '']) =>
      showDialog<String>(
        context: context,
        builder: (_) => _FileNameDialog(title: title, initial: initial),
      );

  Future<void> createFolder() async {
    final name = await nameDialog('Новая папка');
    if (name == null || !mounted) return;
    await run(() async {
      await ref
          .read(apiClientProvider)
          .dio
          .post<dynamic>(
            '$base/folders',
            data: {'name': name, 'parent_id': parent},
          );
    });
  }

  Future<void> upload() async {
    await run(() async {
      final file = await FilePicker.pickFile();
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 25 * 1024 * 1024) {
        throw StateError('Файл не должен превышать 25 МБ');
      }
      await ref
          .read(apiClientProvider)
          .dio
          .post<dynamic>(
            '$base/upload',
            data: FormData.fromMap({
              if (parent != null) 'parent_id': parent,
              'file': MultipartFile.fromBytes(bytes, filename: file.name),
            }),
          );
    });
  }

  Future<void> download(Map<String, dynamic> item) => run(() async {
    final response = await ref
        .read(apiClientProvider)
        .dio
        .get<List<int>>(
          '$base/${item['id']}/download',
          options: Options(responseType: ResponseType.bytes),
        );
    await FilePicker.saveFile(
      fileName: '${item['name']}',
      bytes: Uint8List.fromList(response.data!),
    );
  });

  Future<void> edit(Map<String, dynamic> item, String action) async {
    if (action == 'rename') {
      final name = await nameDialog('Переименовать', '${item['name']}');
      if (name == null || !mounted) return;
      await run(() async {
        await ref
            .read(apiClientProvider)
            .dio
            .patch<dynamic>('$base/${item['id']}', data: {'name': name});
      });
    } else if (action == 'move') {
      await run(() async {
        final folders = await ref.read(
          managementListProvider('$base?folders_only=true').future,
        );
        if (!mounted) return;
        String label(Map<String, dynamic> folder) {
          final parts = ['${folder['name']}'];
          var id = folder['parent_id'];
          while (id != null) {
            final ancestor = folders.where((f) => f['id'] == id).firstOrNull;
            if (ancestor == null) break;
            parts.insert(0, '${ancestor['name']}');
            id = ancestor['parent_id'];
          }
          return parts.join(' / ');
        }

        final target = await showDialog<String>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const AppText('Переместить в папку'),
            children: [
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, ''),
                child: const AppText('Файлы объекта'),
              ),
              for (final folder in folders)
                if (folder['id'] != item['id'])
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, '${folder['id']}'),
                    child: Text(label(folder)),
                  ),
            ],
          ),
        );
        if (target == null || !mounted) return;
        await ref
            .read(apiClientProvider)
            .dio
            .patch<dynamic>(
              '$base/${item['id']}',
              data: {'parent_id': target.isEmpty ? null : target},
            );
      });
    } else if (action == 'archive') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const AppText('Убрать в архив?'),
          content: AppText(
            item['kind'] == 'folder'
                ? 'Папка и всё её содержимое будут скрыты. Файлы сохранятся в базе.'
                : 'Файл будет скрыт из списка и сохранён в базе.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const AppText('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const AppText('Архивировать'),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) {
        await run(() async {
          await ref
              .read(apiClientProvider)
              .dio
              .delete<dynamic>('$base/${item['id']}');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = managementListProvider(path);
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppText(
                      'Мои файлы',
                      style: text.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('object_files_upload'),
                    tooltip: tr(context, 'Загрузить файл'),
                    onPressed: busy ? null : upload,
                    icon: const Icon(LucideIcons.upload),
                  ),
                  IconButton(
                    key: const Key('object_files_new_folder'),
                    tooltip: tr(context, 'Новая папка'),
                    onPressed: busy ? null : createFolder,
                    icon: const Icon(LucideIcons.folderPlus),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('object_files_search'),
                onChanged: (value) => setState(() => search = value),
                decoration: InputDecoration(
                  hintText: tr(context, 'Поиск в папке'),
                  prefixIcon: const Icon(LucideIcons.search),
                  filled: true,
                  fillColor: colors.surfaceContainerLowest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.hardDrive,
                      size: AppSpacing.md,
                      color: colors.onSurfaceVariant,
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() => trail.clear()),
                      child: const AppText('Файлы объекта'),
                    ),
                    for (var i = 0; i < trail.length; i++) ...[
                      const Icon(LucideIcons.chevronRight, size: AppSpacing.md),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(
                                () => trail.removeRange(i + 1, trail.length),
                              ),
                        child: Text('${trail[i]['name']}'),
                      ),
                    ],
                  ],
                ),
              ),
              if (error != null)
                Text(error!, style: TextStyle(color: colors.error)),
            ],
          ),
        ),
        if (busy) const LinearProgressIndicator(),
        Expanded(
          child: ref
              .watch(provider)
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: TextButton(
                    onPressed: () => ref.invalidate(provider),
                    child: const AppText('Қайта жүктеу'),
                  ),
                ),
                data: (items) {
                  final visible = items
                      .where(
                        (item) => '${item['name']}'.toLowerCase().contains(
                          search.trim().toLowerCase(),
                        ),
                      )
                      .toList();
                  visible.sort((a, b) {
                    if (a['kind'] != b['kind']) {
                      return a['kind'] == 'folder' ? -1 : 1;
                    }
                    if (sort == 'date') {
                      return '${b['created_at'] ?? ''}'.compareTo(
                        '${a['created_at'] ?? ''}',
                      );
                    }
                    if (sort == 'size') {
                      return ((b['size'] as num?) ?? 0).compareTo(
                        (a['size'] as num?) ?? 0,
                      );
                    }
                    return '${a['name']}'.toLowerCase().compareTo(
                      '${b['name']}'.toLowerCase(),
                    );
                  });
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${visible.length} / ${items.length}',
                                style: text.labelMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                            PopupMenuButton<String>(
                              key: const Key('object_files_sort'),
                              initialValue: sort,
                              onSelected: (value) =>
                                  setState(() => sort = value),
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'name',
                                  child: AppText('По имени'),
                                ),
                                PopupMenuItem(
                                  value: 'date',
                                  child: AppText('Сначала новые'),
                                ),
                                PopupMenuItem(
                                  value: 'size',
                                  child: AppText('По размеру'),
                                ),
                              ],
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpacing.md,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AppText(
                                      sort == 'name'
                                          ? 'По имени'
                                          : sort == 'date'
                                          ? 'Сначала новые'
                                          : 'По размеру',
                                      style: text.labelMedium,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    const Icon(
                                      LucideIcons.arrowDownWideNarrow,
                                      size: AppSpacing.md,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: visible.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      LucideIcons.folderOpen,
                                      size: AppSpacing.xxl,
                                      color: AppColors.finance,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    AppText(
                                      search.trim().isEmpty
                                          ? 'Папка пока пуста'
                                          : 'Файлы не найдены',
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    if (search.trim().isEmpty)
                                      const AppText(
                                        'Загрузите файл или создайте папку',
                                      ),
                                  ],
                                ),
                              )
                            : Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                ),
                                child: Material(
                                  color: colors.surfaceContainerLowest,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: ListView.separated(
                                    itemCount: visible.length,
                                    separatorBuilder: (_, _) => Divider(
                                      height: 1,
                                      indent: AppSizes.profileAvatar,
                                      color: colors.outlineVariant.withValues(
                                        alpha: .5,
                                      ),
                                    ),
                                    itemBuilder: (context, index) {
                                      final item = visible[index];
                                      final folder = item['kind'] == 'folder';
                                      final name = '${item['name']}';
                                      final extension = name
                                          .split('.')
                                          .last
                                          .toLowerCase();
                                      final image = [
                                        'jpg',
                                        'jpeg',
                                        'png',
                                        'webp',
                                        'heic',
                                      ].contains(extension);
                                      final pdf = extension == 'pdf';
                                      final iconColor = folder
                                          ? AppColors.financeInk
                                          : pdf
                                          ? colors.error
                                          : image
                                          ? AppColors.success
                                          : colors.primary;
                                      final size =
                                          (item['size'] as num?)?.toInt() ?? 0;
                                      final date = DateTime.tryParse(
                                        '${item['created_at']}',
                                      );
                                      return ListTile(
                                        key: Key('object_file_${item['id']}'),
                                        minLeadingWidth: AppSizes.touchTarget,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.md,
                                            ),
                                        leading: Container(
                                          width: AppSizes.touchTarget,
                                          height: AppSizes.touchTarget,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: folder
                                                ? AppColors.finance
                                                : iconColor.withValues(
                                                    alpha: .08,
                                                  ),
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.sm,
                                            ),
                                          ),
                                          child: Icon(
                                            folder
                                                ? LucideIcons.folder
                                                : image
                                                ? LucideIcons.image
                                                : LucideIcons.fileText,
                                            color: iconColor,
                                            size: AppSpacing.lg,
                                          ),
                                        ),
                                        title: Text(
                                          name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: text.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: Text(
                                          [
                                            if (!folder)
                                              size >= 1024 * 1024
                                                  ? '${(size / (1024 * 1024)).toStringAsFixed(1)} МБ'
                                                  : '${(size / 1024).toStringAsFixed(1)} КБ',
                                            if (date != null)
                                              MaterialLocalizations.of(context)
                                                  .formatShortDate(date),
                                          ].join(' · '),
                                          style: text.bodySmall?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                        ),
                                        onTap: busy
                                            ? null
                                            : () {
                                                if (folder) {
                                                  setState(
                                                    () => trail.add(item),
                                                  );
                                                } else {
                                                  download(item);
                                                }
                                              },
                                        trailing: PopupMenuButton<String>(
                                          enabled: !busy,
                                          icon: const Icon(
                                            LucideIcons.ellipsisVertical,
                                            size: AppSpacing.md,
                                          ),
                                          onSelected: (action) =>
                                              edit(item, action),
                                          itemBuilder: (_) => const [
                                            PopupMenuItem(
                                              value: 'rename',
                                              child: AppText('Переименовать'),
                                            ),
                                            PopupMenuItem(
                                              value: 'move',
                                              child: AppText('Переместить'),
                                            ),
                                            PopupMenuItem(
                                              value: 'archive',
                                              child: AppText('Архивировать'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: AppText(
                          'Любые файлы · до 25 МБ каждый',
                          style: text.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
        ),
      ],
    );
  }
}

class _FileNameDialog extends StatefulWidget {
  const _FileNameDialog({required this.title, required this.initial});
  final String title;
  final String initial;
  @override
  State<_FileNameDialog> createState() => _FileNameDialogState();
}

class _FileNameDialogState extends State<_FileNameDialog> {
  late final controller = TextEditingController(text: widget.initial);
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
    insetPadding: const EdgeInsets.all(AppSpacing.lg),
    titlePadding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.lg,
      AppSpacing.lg,
      AppSpacing.sm,
    ),
    contentPadding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.sm,
      AppSpacing.lg,
      AppSpacing.sm,
    ),
    actionsPadding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      0,
      AppSpacing.md,
      AppSpacing.sm,
    ),
    title: AppText(
      widget.title,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w600),
    ),
    content: Form(
      key: form,
      child: TextFormField(
        key: const Key('object_file_name'),
        controller: controller,
        autofocus: true,
        maxLength: 255,
        textInputAction: TextInputAction.done,
        onFieldSubmitted: (_) {
          if (form.currentState!.validate()) {
            Navigator.pop(context, controller.text.trim());
          }
        },
        decoration: InputDecoration(
          hintText: tr(context, 'Название'),
          counterText: '',
          filled: false,
          contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          border: const UnderlineInputBorder(),
          enabledBorder: UnderlineInputBorder(
            borderSide: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          focusedBorder: UnderlineInputBorder(
            borderSide: BorderSide(
              color: Theme.of(context).colorScheme.primary,
              width: 2,
            ),
          ),
        ),
        validator: (value) => value == null || value.trim().isEmpty
            ? tr(context, 'Введите название')
            : null,
      ),
    ),
    actions: [
      Row(
        children: [
          Expanded(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const AppText('Отмена'),
            ),
          ),
          SizedBox(
            height: AppSpacing.lg,
            child: VerticalDivider(
              width: 1,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          Expanded(
            child: TextButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(context, controller.text.trim());
                }
              },
              child: const AppText('Сохранить'),
            ),
          ),
        ],
      ),
    ],
  );
}
