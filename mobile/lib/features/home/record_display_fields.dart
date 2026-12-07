/// Prefer readable names over duplicate foreign keys in record previews.
Map<String, dynamic> recordDisplayFields(Map<String, dynamic> record) {
  final fields = Map<String, dynamic>.from(record);
  bool present(Object? value) => value != null && '$value'.trim().isNotEmpty;
  for (final pair in const {
    'worker_user_id': 'worker_name',
    'brigade_id': 'brigade_name',
    'object_id': 'object_name',
    'master_user_id': 'master_name',
  }.entries) {
    if (present(fields[pair.value])) fields.remove(pair.key);
  }
  if (present(fields['city_name'])) {
    fields.remove('city');
    fields.remove('city_id');
  } else if (present(fields['city'])) {
    fields.remove('city_id');
  }
  final assignment = fields['assignment'];
  if (assignment is Map) {
    fields['assignment'] = recordDisplayFields(
      Map<String, dynamic>.from(assignment),
    );
    if (present(assignment['brigade_name']) ||
        present(assignment['brigade_id'])) {
      fields.remove('brigade_name');
      fields.remove('brigade_id');
    }
  }
  return fields;
}
