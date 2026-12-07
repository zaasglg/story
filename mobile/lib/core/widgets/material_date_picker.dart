import 'package:material_ui/material_ui.dart';

Future<DateTime?> showMaterialDatePicker(
  BuildContext context, {
  required DateTime initialDate,
  DateTime? firstDate,
  DateTime? lastDate,
}) => showDatePicker(
  context: context,
  initialDate: initialDate,
  firstDate: firstDate ?? DateTime(2000),
  lastDate: lastDate ?? DateTime(2100, 12, 31),
);
