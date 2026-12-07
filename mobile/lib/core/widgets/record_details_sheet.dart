import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../localization/localized_widgets.dart';
import '../localization/translations.dart';
import '../../app/design_tokens.dart';

/// Opens record details on a full page, with normal back navigation.
Future<void> showRecordDetailsPage({
  required BuildContext context,
  required String title,
  String? subtitle,
  required WidgetBuilder builder,
  WidgetBuilder? footerBuilder,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (pageContext) => Scaffold(
      appBar: AppBar(title: AppText(title)),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.contentWidth),
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              children: [
                if (subtitle != null && subtitle.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    child: AppText(
                      subtitle,
                      style: Theme.of(pageContext).textTheme.bodyMedium
                          ?.copyWith(
                            color: Theme.of(pageContext)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                    ),
                  ),
                builder(pageContext),
                if (footerBuilder != null)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: footerBuilder(pageContext),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);

/// Record details share one scrollable body and an optional pinned action bar.
Future<void> showRecordDetailsSheet({
  required BuildContext context,
  required String title,
  String? subtitle,
  required WidgetBuilder builder,
  WidgetBuilder? footerBuilder,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: false,
  constraints: BoxConstraints(
    maxWidth: 720,
    maxHeight: MediaQuery.sizeOf(context).height * .9,
  ),
  builder: (sheetContext) {
    final theme = Theme.of(sheetContext);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 14),
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 12, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                            height: 1.3,
                          ),
                        ),
                        if (subtitle != null && subtitle.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          AppText(
                            subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton.filledTonal(
                    tooltip: tr(sheetContext, 'Закрыть'),
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 16),
                child: builder(sheetContext),
              ),
            ),
            if (footerBuilder != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: footerBuilder(sheetContext),
              ),
          ],
        ),
      ),
    );
  },
);

/// Compact property row; long content and large text stack without truncation.
class RecordDetailField extends StatelessWidget {
  const RecordDetailField({
    required this.label,
    required this.value,
    super.key,
  });
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      final stacked =
          constraints.maxWidth < 280 ||
          MediaQuery.textScalerOf(context).scale(14) > 19 ||
          value.contains('\n') ||
          value.length > 55;
      final caption = AppText(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          height: 1.5,
        ),
      );
      final content = SelectableText(
        value,
        textAlign: stacked ? TextAlign.start : TextAlign.end,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurface,
          fontWeight: FontWeight.w500,
          height: 1.5,
        ),
      );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [caption, const SizedBox(height: 4), content],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: caption),
                  const SizedBox(width: 20),
                  Expanded(flex: 3, child: content),
                ],
              ),
      );
    },
  );
}
