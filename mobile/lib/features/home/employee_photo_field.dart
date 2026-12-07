import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'dart:typed_data';

import '../../app/theme.dart';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/employee_photo.dart';

class EmployeePhotoField extends StatefulWidget {
  const EmployeePhotoField({
    required this.controller,
    required this.bytes,
    required this.onChanged,
    required this.enabled,
    this.label = 'Фото сотрудника',
    this.icon = LucideIcons.circleUserRound,
    this.circular = true,
    super.key,
  });
  final TextEditingController controller;
  final Uint8List? bytes;
  final ValueChanged<Uint8List?> onChanged;
  final bool enabled;
  final String label;
  final IconData icon;
  final bool circular;
  @override
  State<EmployeePhotoField> createState() => _EmployeePhotoFieldState();
}

class _EmployeePhotoFieldState extends State<EmployeePhotoField> {
  bool picking = false;
  String? error;

  Future<void> pick() async {
    setState(() {
      picking = true;
      error = null;
    });
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90,
        requestFullMetadata: false,
      );
      if (image == null) return;
      if (await image.length() > 5 * 1024 * 1024) {
        if (mounted) setState(() => error = 'Фото должно быть не больше 5 МБ.');
        return;
      }
      final bytes = await image.readAsBytes();
      if (mounted) widget.onChanged(bytes);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Не удалось выбрать фото. Попробуйте другой файл.',
        );
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = widget.bytes != null || widget.controller.text.isNotEmpty;
    final fallback = ColoredBox(
      color: AppColors.surfaceContainerHigh,
      child: Center(
        child: Icon(widget.icon, size: 40, color: AppColors.onSurfaceVariant),
      ),
    );
    return Container(
      color: AppColors.surfaceContainerLow,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            widget.label,
            style: TextStyle(fontSize: 13, color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 76,
                height: 76,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    widget.circular ? 38 : 16,
                  ),
                  child: widget.bytes != null
                      ? Image.memory(
                          widget.bytes!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => fallback,
                        )
                      : EmployeePhoto(
                          url: widget.controller.text,
                          fallback: fallback,
                        ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: widget.enabled && !picking ? pick : null,
                      child: AppText(
                        picking
                            ? 'Выбор фото…'
                            : hasPhoto
                            ? 'Заменить фото'
                            : 'Загрузить фото',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                    AppText(
                      'JPG, PNG или WebP · до 5 МБ',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (hasPhoto)
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: widget.enabled && !picking
                  ? () {
                      widget.controller.clear();
                      widget.onChanged(null);
                      setState(() => error = null);
                    }
                  : null,
              child: AppText(
                'Убрать фото',
                style: TextStyle(fontSize: 14, color: AppColors.error),
              ),
            ),
          if (error != null)
            AppText(
              error!,
              style: TextStyle(fontSize: 12, color: AppColors.error),
            ),
        ],
      ),
    );
  }
}
