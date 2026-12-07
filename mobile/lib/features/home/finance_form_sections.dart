import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../core/localization/localized_widgets.dart';
import 'admin_resources.dart';

class FinanceFormSections extends StatelessWidget {
  const FinanceFormSections({
    required this.fields,
    required this.fieldBuilder,
    super.key,
  });
  final List<AdminField> fields;
  final Widget Function(AdminField) fieldBuilder;

  @override
  Widget build(BuildContext context) {
    const groups = {
      'Сумма и дата': ['amount', 'currency', 'revenue_date', 'expense_date'],
      'Место и получатель': ['city_id', 'object_id', 'recipient'],
      'Назначение и документы': [
        'category',
        'change_reason',
        'comment',
        'attachment_url',
        'receipt_url',
      ],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in groups.entries)
          if (fields.any((field) => group.value.contains(field.key)))
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppText(
                    group.key,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (final key in group.value)
                    for (final field in fields.where(
                      (field) => field.key == key,
                    ))
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: fieldBuilder(field),
                      ),
                ],
              ),
            ),
        for (final field in fields)
          if (!groups.values.any((keys) => keys.contains(field.key)))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: fieldBuilder(field),
            ),
      ],
    );
  }
}
