String formatDateTimeValue(Object? value, {bool dateOnly = false}) {
  final parsed = DateTime.tryParse('$value');
  if (parsed == null) return value == null ? '—' : '$value';
  final date = parsed.isUtc ? parsed.toLocal() : parsed;
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final dateText = '$day.$month.${date.year}';
  if (dateOnly) return dateText;
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '$dateText, $hour:$minute';
}

String formatTemporalValue(Object? value) {
  if (value == null) return '—';
  final text = '$value';
  if (RegExp(r'^\d{4}-\d{2}-\d{2}T').hasMatch(text)) {
    return formatDateTimeValue(text);
  }
  if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
    return formatDateTimeValue(text, dateOnly: true);
  }
  final time = RegExp(r'^(\d{2}):(\d{2})(?::\d{2})?$').firstMatch(text);
  if (time != null) return '${time[1]}:${time[2]}';
  return text;
}

/// Keep the object-local wall clock supplied by the server, including its date.
String formatObjectDateTime(Object? value) {
  if (value == null) return '—';
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?:T(\d{2}):(\d{2}))?')
      .firstMatch('$value');
  if (match == null) return '$value';
  return '${match[3]}.${match[2]}.${match[1]}${match[4] == null ? '' : ', ${match[4]}:${match[5]}'}';
}
