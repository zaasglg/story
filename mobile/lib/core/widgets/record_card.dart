import 'package:material_ui/material_ui.dart';

import '../localization/localized_widgets.dart';
import '../../app/design_tokens.dart';

/// A rounded resource card with adaptive title and status placement.
class RecordCard extends StatelessWidget {
  const RecordCard({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.cover,
    this.status,
    this.compact = false,
    this.trailing,
    super.key,
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? cover;
  final String? status;
  final bool compact;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(
          compact ? AppRadius.md : AppRadius.lg,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            if (cover != null)
              InkWell(
                onTap: onTap,
                child: AspectRatio(
                  aspectRatio: AppSizes.objectPhotoAspectRatio,
                  child: cover!,
                ),
              ),
            ListTile(
              contentPadding: EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: compact ? AppSpacing.sm : AppSpacing.md,
              ),
              minLeadingWidth: AppSizes.touchTarget,
              horizontalTitleGap: AppSpacing.md,
              leading: leading,
              trailing: trailing,
              title: _RecordTitle(title: title, status: status),
              subtitle: subtitle,
              titleTextStyle: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
                height: 1.35,
              ),
              subtitleTextStyle: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
              onTap: onTap,
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordTitle extends StatelessWidget {
  const _RecordTitle({required this.title, required this.status});
  final Widget title;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (status == null || status!.isEmpty) return title;
    final badge = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: AppText(
        status!,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
        if (constraints.maxWidth < AppSizes.recordCompactWidth * scale) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              const SizedBox(height: AppSpacing.sm),
              badge,
              const SizedBox(height: AppSpacing.xs),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: title),
            const SizedBox(width: AppSpacing.sm),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * .35),
              child: badge,
            ),
          ],
        );
      },
    );
  }
}
