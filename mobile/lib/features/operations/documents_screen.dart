import '../../core/widgets/material_select_field.dart';

import '../../app/design_tokens.dart';
import '../../core/widgets/lazy_record_list.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'dart:typed_data';

import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/localization/date_time_format.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/material_date_picker.dart';
import '../auth/data/auth_repository.dart';
import '../home/management_repository.dart';
import 'work_screen.dart';

const _documentTypes = [
  'PASSPORT',
  'MEDICAL',
  'CONTRACT',
  'CERTIFICATE',
  'SAFETY',
  'OTHER',
];

String _documentType(String value) => switch (value) {
  'PASSPORT' => 'Паспорт',
  'MEDICAL' => 'Медицинская книжка',
  'CONTRACT' => 'Трудовой договор',
  'CERTIFICATE' => 'Сертификат',
  'SAFETY' => 'Удостоверение по технике безопасности',
  _ => 'Другой документ',
};

String _documentStatus(String value) => switch (value) {
  'ACTIVE' => 'Действует',
  'EXPIRING' => 'Скоро истекает',
  'EXPIRED' => 'Просрочен',
  _ => 'Без срока действия',
};

Color _statusColor(String value) => switch (value) {
  'ACTIVE' => AppColors.tertiary,
  'EXPIRING' => AppColors.secondary,
  'EXPIRED' => AppColors.error,
  _ => AppColors.onSurfaceVariant,
};

class DocumentsPage extends StatelessWidget {
  const DocumentsPage({
    this.admin = false,
    this.ownerId,
    this.ownerName,
    super.key,
  });
  final bool admin;
  final String? ownerId;
  final String? ownerName;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: AppText(
        ownerId != null
            ? 'Документы сотрудника'
            : admin
            ? 'Документы сотрудников'
            : 'Мои документы',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: AppColors.onNavigation,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: AppColors.executiveHeader,
      foregroundColor: AppColors.onNavigation,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    body: DocumentsContent(
      admin: admin,
      ownerId: ownerId,
      ownerName: ownerName,
    ),
  );
}

class OwnDocumentsScreen extends StatelessWidget {
  const OwnDocumentsScreen({super.key});
  @override
  Widget build(BuildContext context) => const DocumentsContent();
}

class AdminDocumentsScreen extends StatelessWidget {
  const AdminDocumentsScreen({super.key});
  @override
  Widget build(BuildContext context) => const DocumentsContent(admin: true);
}

class DocumentsContent extends ConsumerWidget {
  const DocumentsContent({
    this.admin = false,
    this.ownerId,
    this.ownerName,
    super.key,
  });
  final bool admin;
  final String? ownerId;
  final String? ownerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = admin ? '/admin/documents' : '/me/documents';
    final provider = workDaysProvider(
      ownerId == null ? path : '$path?worker_user_id=$ownerId',
    );
    final owners = admin
        ? ref.watch(managementListProvider('/admin/document-owners'))
        : null;
    final rows = ref.watch(provider);
    final names = {
      for (final owner in owners?.asData?.value ?? <Map<String, dynamic>>[])
        '${owner['id']}': '${owner['full_name']}',
    };
    Future<void> upload() async {
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => _DocumentUploadScreen(
            workers: owners?.asData?.value ?? [],
            own: !admin,
            ownerId: ownerId,
          ),
        ),
      );
      if (!context.mounted) return;
      if (saved == true) {
        ref.invalidate(provider);
        ref.invalidate(workDaysProvider('/me/documents'));
        ref.invalidate(workDaysProvider('/admin/documents'));
      }
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(provider);
        await ref.read(provider.future);
      },
      child: LazyRecordList(
        itemCount: rows.asData?.value.length ?? 0,
        itemBuilder: (context, index) {
          final row = rows.requireValue[index];
          return _DocumentCard(
            row: row,
            workerName: admin ? names['${row['worker_user_id']}'] : null,
            onDownload: () => _download(context, ref, row, admin),
            onDelete: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const AppText('Архивировать документ?'),
                  content: AppText('${row['title']}'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const AppText('Отмена'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      child: const AppText('Архивировать'),
                    ),
                  ],
                ),
              );
              if (confirmed != true) return;
              try {
                await ref
                    .read(apiClientProvider)
                    .dio
                    .delete<void>('$path/${row['id']}');
                ref.invalidate(provider);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: AppText('Не удалось архивировать документ.'),
                    ),
                  );
                }
              }
            },
          );
        },
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSizes.navigationHeight + AppSpacing.md,
        ),
        physics: const AlwaysScrollableScrollPhysics(),
        header: [
          _DocumentCollectionHeader(
            name: ownerName,
            admin: admin,
            count: rows.asData?.value.length,
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            key: const Key('upload_employee_document'),
            onPressed: !admin || ownerId != null || owners?.hasValue == true
                ? upload
                : null,
            icon: const Icon(LucideIcons.upload),
            label: const AppText('Загрузить документ'),
          ),
          if (owners?.hasError == true)
            TextButton(
              onPressed: () => ref.invalidate(
                managementListProvider('/admin/document-owners'),
              ),
              child: const AppText('Повторить загрузку сотрудников'),
            ),
          const SizedBox(height: AppSpacing.lg),
          ...rows.when(
            loading: () => const <Widget>[
              Center(child: CircularProgressIndicator()),
            ],
            error: (_, _) => <Widget>[
              TextButton(
                onPressed: () => ref.invalidate(provider),
                child: const AppText(
                  'Не удалось загрузить документы. Повторить',
                ),
              ),
            ],
            data: (items) => <Widget>[
              if (items.isEmpty) const _EmptyDocuments(),
            ],
          ),
        ],
      ),
    );
  }
}

class _DocumentCollectionHeader extends StatelessWidget {
  const _DocumentCollectionHeader({
    required this.name,
    required this.admin,
    required this.count,
  });
  final String? name;
  final bool admin;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final initials = name
        ?.split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first)
        .join();
    return Material(
      color: AppColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: AppSizes.employeeAvatar / 2,
                  backgroundColor: AppColors.primary.withValues(alpha: .09),
                  child: initials == null
                      ? Icon(LucideIcons.folderOpen, color: AppColors.primary)
                      : Text(
                          initials,
                          style: text.titleLarge?.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        name ??
                            (admin ? 'Документы команды' : 'Личные документы'),
                        style: text.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      AppText(
                        count == null
                            ? 'Загрузка документов…'
                            : 'Файлов: $count',
                        style: text.bodyMedium?.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppText('Паспорт, медкнижка, договор и сертификаты'),
            const SizedBox(height: AppSpacing.sm),
            AppText(
              'PDF, JPG, PNG, WebP · до 10 МБ',
              style: text.bodySmall?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyDocuments extends StatelessWidget {
  const _EmptyDocuments();

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surfaceContainerLow,
    borderRadius: BorderRadius.circular(AppRadius.lg),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: .06),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              LucideIcons.files,
              size: AppSizes.brandMark,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppText(
            'Документов пока нет',
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppText(
            'Загрузите первый документ с помощью кнопки выше. Файлы появятся здесь.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppColors.onSurfaceVariant),
          ),
        ],
      ),
    ),
  );
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.row,
    required this.onDownload,
    this.workerName,
    this.onDelete,
  });
  final Map<String, dynamic> row;
  final String? workerName;
  final Future<void> Function() onDownload;
  final Future<void> Function()? onDelete;

  @override
  Widget build(BuildContext context) {
    final status = '${row['status']}';
    final color = _statusColor(status);
    final expiry = row['expires_at'] == null
        ? 'Без срока действия'
        : formatTemporalValue(row['expires_at']);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(LucideIcons.contactRound, color: color),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  '${row['title']}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                AppText(
                  _documentType('${row['document_type']}'),
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                if (workerName != null)
                  Text(
                    workerName!,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 8,
                  runSpacing: 5,
                  children: [
                    AppText(
                      _documentStatus(status),
                      style: TextStyle(
                        fontSize: 12,
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    AppText(
                      expiry,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'download') await onDownload();
              if (value == 'delete') await onDelete?.call();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'download', child: AppText('Скачать')),
              if (onDelete != null)
                const PopupMenuItem(
                  value: 'delete',
                  child: AppText('Архивировать'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DocumentUploadScreen extends ConsumerStatefulWidget {
  const _DocumentUploadScreen({
    required this.workers,
    this.own = false,
    this.ownerId,
  });
  final bool own;
  final String? ownerId;
  final List<Map<String, dynamic>> workers;
  @override
  ConsumerState<_DocumentUploadScreen> createState() =>
      _DocumentUploadScreenState();
}

class _DocumentUploadScreenState extends ConsumerState<_DocumentUploadScreen> {
  final title = TextEditingController();
  final issue = TextEditingController();
  final expiry = TextEditingController();
  String? worker;
  String type = 'PASSPORT';
  Uint8List? bytes;
  String? filename;
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    worker = widget.ownerId;
  }

  @override
  void dispose() {
    title.dispose();
    issue.dispose();
    expiry.dispose();
    super.dispose();
  }

  Future<void> pickFile() async {
    try {
      final result = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      );
      final file = result;
      if (file != null) {
        final content = await file.readAsBytes();
        if (!mounted) return;
        if (content.length > 10 * 1024 * 1024) {
          setState(() => error = 'Файл должен быть не больше 10 МБ.');
          return;
        }
        setState(() {
          bytes = content;
          filename = file.name;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Не удалось открыть файл. Попробуйте ещё раз.');
      }
    }
  }

  Future<void> pickDate(TextEditingController controller) async {
    final date = await showMaterialDatePicker(
      context,
      initialDate: DateTime.tryParse(controller.text) ?? DateTime.now(),
    );
    if (date != null) controller.text = date.toIso8601String().substring(0, 10);
  }

  Future<void> save() async {
    if ((!widget.own && worker == null) ||
        title.text.trim().isEmpty ||
        bytes == null ||
        filename == null) {
      setState(
        () => error = widget.own || widget.ownerId != null
            ? 'Укажите название и выберите файл.'
            : 'Заполните сотрудника, название и выберите файл.',
      );
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .post(
            widget.own ? '/me/documents' : '/admin/documents',
            data: FormData.fromMap({
              if (!widget.own) 'worker_user_id': worker,
              'document_type': type,
              'title': title.text.trim(),
              if (issue.text.isNotEmpty) 'issue_date': issue.text,
              if (expiry.text.isNotEmpty) 'expires_at': expiry.text,
              'file': MultipartFile.fromBytes(
                bytes!,
                filename: filename,
                contentType: DioMediaType.parse(documentMime(filename!)),
              ),
            }),
          );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() => error = 'Не удалось загрузить документ.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: AppText(
        'Добавить документ',
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: AppColors.onNavigation),
      ),
      backgroundColor: AppColors.executiveHeader,
      foregroundColor: AppColors.onNavigation,
    ),
    body: AbsorbPointer(
      absorbing: saving,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (!widget.own && widget.ownerId == null)
            MaterialSelectField<String>(
              initialValue: worker,
              decoration: const InputDecoration(labelText: 'Сотрудник'),
              items: [
                for (final item in widget.workers)
                  DropdownMenuItem(
                    value: '${item['id']}',
                    child: Text('${item['full_name']}'),
                  ),
              ],
              onChanged: (value) => setState(() => worker = value),
            ),
          const SizedBox(height: 12),
          MaterialSelectField<String>(
            initialValue: type,
            decoration: const InputDecoration(labelText: 'Тип документа'),
            items: [
              for (final value in _documentTypes)
                DropdownMenuItem(
                  value: value,
                  child: AppText(_documentType(value)),
                ),
            ],
            onChanged: (value) => setState(() => type = value ?? type),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: title,
            decoration: const InputDecoration(labelText: 'Название'),
          ),
          const SizedBox(height: 12),
          _dateField('Дата выдачи', issue),
          const SizedBox(height: 12),
          _dateField('Действует до', expiry),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: saving ? null : pickFile,
            icon: const Icon(LucideIcons.paperclip),
            label: AppText(filename ?? 'Выбрать файл'),
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            AppText(error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: saving ? null : save,
            child: saving
                ? CircularProgressIndicator(color: AppColors.onPrimary)
                : const AppText('Загрузить документ'),
          ),
        ],
      ),
    ),
  );

  Widget _dateField(String label, TextEditingController controller) =>
      TextField(
        controller: controller,
        readOnly: true,
        onTap: () => pickDate(controller),
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: IconButton(
            onPressed: () => pickDate(controller),
            icon: const Icon(LucideIcons.calendarDays),
          ),
        ),
      );
}

Future<void> _download(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> row,
  bool admin,
) async {
  try {
    final path = admin
        ? '/admin/documents/${row['id']}/file'
        : '/me/documents/${row['id']}/file';
    final response = await ref
        .read(apiClientProvider)
        .dio
        .get<List<int>>(
          path,
          options: Options(responseType: ResponseType.bytes),
        );
    await FilePicker.saveFile(
      dialogTitle: 'Сохранить документ',
      fileName: '${row['filename']}',
      bytes: Uint8List.fromList(response.data!),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('Не удалось скачать документ.')),
      );
    }
  }
}

String documentMime(String filename) {
  final lower = filename.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
}
