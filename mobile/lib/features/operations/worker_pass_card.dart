import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme.dart';
import '../../app/design_tokens.dart';
import 'pass_details_panel.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/widgets/employee_pass.dart';

bool passQrIsValid(Map<String, dynamic> data) {
  final expiry = DateTime.tryParse('${data['expires_at']}');
  return data['status'] == 'ACTIVE' &&
      expiry != null &&
      expiry.isAfter(DateTime.now()) &&
      data['qr_png_base64'] is String;
}

class PassQrImage extends StatelessWidget {
  const PassQrImage({required this.data, super.key});
  final Map<String, dynamic> data;
  @override
  Widget build(BuildContext context) {
    if (!passQrIsValid(data)) {
      return const Center(child: AppText('Обновите QR-код'));
    }
    try {
      return Image.memory(
        base64Decode(data['qr_png_base64'] as String),
        fit: BoxFit.contain,
        gaplessPlayback: true,
        filterQuality: FilterQuality.none,
        semanticLabel: tr(context, 'QR-код пропуска'),
        errorBuilder: (_, _, _) =>
            const Center(child: AppText('Обновите QR-код')),
      );
    } on FormatException {
      return const Center(child: AppText('Обновите QR-код'));
    }
  }
}

class WorkerPassCard extends StatelessWidget {
  const WorkerPassCard({
    required this.data,
    required this.onEnlarge,
    required this.onRefresh,
    required this.onCopy,
    super.key,
  });

  final Map<String, dynamic> data;
  final VoidCallback onEnlarge;
  final VoidCallback onRefresh;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final active = data['status'] == 'ACTIVE';
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: AppText(
                'Менің пропускым',
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            _PassBadge(
              label: active ? 'Белсенді' : 'Кіруге рұқсат жоқ',
              active: active,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        EmployeePass(
          data: data,
          role: data['role'] == 'MASTER' ? 'Мастер' : 'Работник',
          qr: active ? PassQrImage(data: data) : null,
        ),
        const SizedBox(height: AppSpacing.md),
        PassDetailsPanel(data: data, onEnlarge: onEnlarge),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.md,
          children: [
            TextButton.icon(
              onPressed: onRefresh,
              icon: const Icon(LucideIcons.refreshCw, size: AppSpacing.md),
              label: const AppText('Жаңарту'),
            ),
            if (passQrIsValid(data))
              TextButton.icon(
                onPressed: onCopy,
                icon: const Icon(
                  LucideIcons.clipboardList,
                  size: AppSpacing.md,
                ),
                label: const AppText('Кодты көшіру'),
              ),
          ],
        ),
      ],
    );
  }
}

class _PassBadge extends StatelessWidget {
  const _PassBadge({required this.label, required this.active});
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.sm,
    ),
    decoration: BoxDecoration(
      color: active ? AppColors.successContainer : AppColors.errorContainer,
      borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
    child: AppText(
      label,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: active ? AppColors.success : AppColors.error,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
