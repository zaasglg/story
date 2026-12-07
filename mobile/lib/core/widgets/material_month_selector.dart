import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../localization/localized_widgets.dart';
import '../localization/translations.dart';
import 'material_select_field.dart';

class MaterialMonthSelector extends StatelessWidget {
  const MaterialMonthSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 0),
    this.label,
  });
  final DateTime value;
  final EdgeInsetsGeometry padding;
  final String? label;
  final ValueChanged<DateTime> onChanged;
  static const _months = [
    'Январь',
    'Февраль',
    'Март',
    'Апрель',
    'Май',
    'Июнь',
    'Июль',
    'Август',
    'Сентябрь',
    'Октябрь',
    'Ноябрь',
    'Декабрь',
  ];

  Future<void> _pickMonth(BuildContext context) async {
    var month = value.month;
    var year = value.year;
    final selected = await showDialog<DateTime>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Выберите месяц'),
        content: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MaterialSelectField<int>(
                initialValue: month,
                decoration: InputDecoration(labelText: tr(context, 'Месяц')),
                items: [
                  for (var i = 0; i < _months.length; i++)
                    DropdownMenuItem(value: i + 1, child: AppText(_months[i])),
                ],
                onChanged: (selected) {
                  if (selected != null) month = selected;
                },
              ),
              const SizedBox(height: 16),
              MaterialSelectField<int>(
                initialValue: year,
                decoration: InputDecoration(labelText: tr(context, 'Год')),
                items: [
                  for (var y = 2000; y <= 2100; y++)
                    DropdownMenuItem(value: y, child: AppText('$y')),
                ],
                onChanged: (selected) {
                  if (selected != null) year = selected;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const AppText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, DateTime(year, month)),
            child: const AppText('Готово'),
          ),
        ],
      ),
    );
    if (context.mounted && selected != null) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Material(
      color: AppColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: [
          IconButton(
            tooltip: tr(context, 'Предыдущий месяц'),
            onPressed: () => onChanged(DateTime(value.year, value.month - 1)),
            icon: const Icon(LucideIcons.chevronLeft, size: 18),
          ),
          Expanded(
            child: TextButton(
              key: const ValueKey('month-picker'),
              onPressed: () => _pickMonth(context),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AppText(
                        label ?? '${_months[value.month - 1]} ${value.year}',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.onSurface,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(LucideIcons.chevronDown, size: 16),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: tr(context, 'Следующий месяц'),
            onPressed: () => onChanged(DateTime(value.year, value.month + 1)),
            icon: const Icon(LucideIcons.chevronRight, size: 18),
          ),
        ],
      ),
    ),
  );
}
