import 'date_time_format.dart';

const employeeIdentityLabels = {
  'birth_date': 'Дата рождения',
  'birth_place': 'Место рождения',
  'gender': 'Пол',
  'iin': 'ИИН',
  'citizenship': 'Гражданство',
  'identity_document_type': 'Тип документа',
  'document_series': 'Серия документа',
  'passport_number': 'Номер документа',
  'document_issued_by': 'Кем выдан',
  'document_issue_date': 'Дата выдачи документа',
  'document_expiry_date': 'Срок действия документа',
  'registration_address': 'Адрес регистрации',
};

String employeeIdentityValue(String key, Object? value) {
  if (value == null || '$value'.trim().isEmpty) return 'Не указано';
  if (key.endsWith('_date')) return formatTemporalValue(value);
  return const {
        'PASSPORT': 'Паспорт',
        'ID_CARD': 'Удостоверение личности',
        'RESIDENCE_PERMIT': 'Вид на жительство',
        'MALE': 'Мужской',
        'FEMALE': 'Женский',
      }[value] ??
      '$value';
}
