import '../../core/localization/date_time_format.dart';

enum AdminFieldKind { text, number, integer, date, time, timestamp, password }

class AdminField {
  const AdminField(
    this.key,
    this.label, {
    this.required = true,
    this.kind = AdminFieldKind.text,
    this.source,
    this.choices,
    this.initial,
    this.min,
    this.max,
    this.minLength,
    this.maxLength,
  });
  final String key;
  final String label;
  final bool required;
  final AdminFieldKind kind;
  final String? source;
  final List<String>? choices;
  final String? initial;
  final double? min;
  final double? max;
  final int? minLength;
  final int? maxLength;
}

const workerField = AdminField(
  'worker_user_id',
  'Сотрудник',
  source: '/admin/workers',
);
const cityField = AdminField('city_id', 'Город', source: '/cities');
const brigadeField = AdminField(
  'brigade_id',
  'Бригада',
  source: '/admin/brigades',
);
const objectField = AdminField('object_id', 'Объект', source: '/admin/objects');
const currencyField = AdminField(
  'currency',
  'Валюта',
  initial: 'RUB',
  choices: ['RUB', 'KZT', 'USD', 'EUR'],
);
const commentField = AdminField(
  'comment',
  'Комментарий',
  required: false,
  maxLength: 2000,
);

class AdminResource {
  const AdminResource(
    this.path,
    this.title,
    this.fields, {
    this.editFields,
    this.editMethod = 'PATCH',
    this.canDelete = true,
    this.canCreate = true,
    this.note,
  });
  final String path;
  final String title;
  final List<AdminField> fields;
  final List<AdminField>? editFields;
  final String editMethod;
  final bool canDelete;
  final bool canCreate;
  final String? note;
}

// Employee numbers are assigned by the server when a worker is created.
const _workerEditable = [
  AdminField('position', 'Должность', required: false, maxLength: 128),
  AdminField('full_name', 'ФИО', maxLength: 255),
  AdminField(
    'birth_date',
    'Дата рождения',
    kind: AdminFieldKind.date,
    required: false,
  ),
  AdminField('birth_place', 'Место рождения', required: false, maxLength: 255),
  AdminField('gender', 'Пол', required: false, choices: ['MALE', 'FEMALE']),
  AdminField('iin', 'ИИН', required: false, minLength: 12, maxLength: 12),
  AdminField('citizenship', 'Гражданство', required: false, maxLength: 128),
  AdminField('city_id', 'Город', source: '/cities', required: false),
  AdminField(
    'hire_date',
    'Дата приёма',
    kind: AdminFieldKind.date,
    required: false,
  ),
  AdminField(
    'identity_document_type',
    'Тип документа',
    required: false,
    choices: ['PASSPORT', 'ID_CARD', 'RESIDENCE_PERMIT'],
  ),
  AdminField(
    'document_series',
    'Серия документа',
    required: false,
    maxLength: 32,
  ),
  AdminField(
    'passport_number',
    'Номер документа',
    required: false,
    minLength: 3,
    maxLength: 64,
  ),
  AdminField(
    'document_issued_by',
    'Кем выдан',
    required: false,
    maxLength: 255,
  ),
  AdminField(
    'document_issue_date',
    'Дата выдачи документа',
    kind: AdminFieldKind.date,
    required: false,
  ),
  AdminField(
    'document_expiry_date',
    'Срок действия документа',
    kind: AdminFieldKind.date,
    required: false,
  ),
  AdminField(
    'registration_address',
    'Адрес регистрации',
    required: false,
    maxLength: 1000,
  ),
  AdminField('photo_url', 'Фото сотрудника', required: false, maxLength: 2048),
];
const _scheduleEditable = [
  AdminField(
    'approved',
    'График утверждён',
    choices: ['true', 'false'],
    initial: 'true',
  ),
  AdminField(
    'is_working_day',
    'Рабочий день объекта',
    choices: ['true', 'false'],
    initial: 'true',
  ),
  brigadeField,
  objectField,
  AdminField('work_date', 'Дата смены', kind: AdminFieldKind.date),
  AdminField(
    'shift_start',
    'Начало смены',
    kind: AdminFieldKind.time,
    initial: '08:00',
  ),
  AdminField(
    'shift_end',
    'Конец смены',
    kind: AdminFieldKind.time,
    initial: '18:00',
  ),
];
const _attendanceEditable = [
  AdminField(
    'status',
    'Посещаемость',
    choices: ['PRESENT', 'ABSENT', 'LATE', 'EXCUSED'],
    initial: 'PRESENT',
  ),
  AdminField(
    'check_in',
    'Приход',
    kind: AdminFieldKind.timestamp,
    required: false,
  ),
  AdminField(
    'check_out',
    'Уход',
    kind: AdminFieldKind.timestamp,
    required: false,
  ),
  AdminField('comment', 'Комментарий', required: false, maxLength: 1000),
];
const _workDayEditable = [
  AdminField(
    'hours',
    'Часы',
    kind: AdminFieldKind.number,
    required: false,
    min: 0,
    max: 24,
  ),
  AdminField(
    'm3',
    'Объём, м³',
    kind: AdminFieldKind.number,
    required: false,
    min: 0,
  ),
  AdminField(
    'status',
    'Статус',
    choices: ['DRAFT', 'APPROVED', 'REJECTED'],
    initial: 'DRAFT',
  ),
  AdminField(
    'check_in',
    'Приход',
    kind: AdminFieldKind.timestamp,
    required: false,
  ),
  AdminField(
    'check_out',
    'Уход',
    kind: AdminFieldKind.timestamp,
    required: false,
  ),
];
const objectFields = [
  AdminField('progress_unit', 'Единицы плана', choices: ['hours', 'm3']),
  AdminField(
    'planned_hours',
    'План, часов',
    required: false,
    kind: AdminFieldKind.number,
    min: .01,
    max: 999999999999.99,
  ),
  AdminField(
    'planned_volume_m3',
    'План, м³',
    required: false,
    kind: AdminFieldKind.number,
    min: .01,
    max: 999999999999.99,
  ),
  AdminField(
    'start_date',
    'Дата начала',
    kind: AdminFieldKind.date,
    required: false,
  ),
  AdminField(
    'estimated_end_date',
    'Плановая дата завершения',
    kind: AdminFieldKind.date,
    required: false,
  ),
  AdminField(
    'responsible_master_user_id',
    'Ответственный мастер',
    source: '/boss/masters',
    required: false,
  ),
  AdminField('name', 'Название', maxLength: 255),
  cityField,
  AdminField('address', 'Адрес', maxLength: 2000),
  AdminField(
    'status',
    'Статус',
    choices: ['PLANNED', 'ACTIVE', 'PAUSED', 'COMPLETED'],
    initial: 'PLANNED',
  ),
];
const objectEditFields = [
  ...objectFields,
  AdminField('photo_url', 'Фото объекта', required: false, maxLength: 128),
];
const _brigadeFields = [
  AdminField('name', 'Название', maxLength: 128),
  cityField,
  AdminField(
    'master_user_id',
    'Мастер',
    source: '/admin/masters',
    required: false,
  ),
];
const _expenseFields = [
  cityField,
  AdminField('object_id', 'Объект', source: '/admin/objects', required: false),
  AdminField('expense_date', 'Дата расхода', kind: AdminFieldKind.date),
  AdminField('amount', 'Сумма', kind: AdminFieldKind.number, min: .01),
  currencyField,
  AdminField(
    'category',
    'Категория',
    choices: [
      'salary',
      'bonus',
      'material',
      'transport',
      'food',
      'accommodation',
      'equipment',
      'fuel',
      'other',
    ],
    initial: 'other',
  ),
  commentField,
  AdminField('receipt_url', 'Ссылка на чек', required: false, maxLength: 2048),
];
const _authorizationFields = [
  AdminField(
    'worker_user_id',
    'Сотрудник',
    source: '/admin/authorization-employees',
  ),
  AdminField('valid_from', 'Действует с', kind: AdminFieldKind.date),
  AdminField('valid_until', 'Действует до', kind: AdminFieldKind.date),
  AdminField('reference', 'Основание / документ', maxLength: 255),
];

const adminResources = <String, AdminResource>{
  '/admin/object-calendar': AdminResource(
    '/admin/object-calendar',
    'Календарь объектов',
    [
      objectField,
      AdminField('work_date', 'Дата', kind: AdminFieldKind.date),
      AdminField(
        'is_working_day',
        'Объект работает',
        choices: ['true', 'false'],
        initial: 'false',
      ),
      AdminField('reason', 'Причина', minLength: 3, maxLength: 2000),
    ],
    canDelete: false,
    note: 'Повторное сохранение объекта и даты заменяет исключение. История остаётся в аудите.',
  ),
  '/admin/cities': AdminResource(
    '/admin/cities',
    'Города',
    [
      AdminField('name', 'Название', maxLength: 128),
      AdminField(
        'timezone',
        'Часовой пояс',
        initial: 'Europe/Moscow',
        maxLength: 64,
      ),
    ],
    editFields: [
      AdminField('name', 'Название', maxLength: 128),
      AdminField('timezone', 'Часовой пояс', maxLength: 64),
    ],
    canDelete: false,
    note: 'Выберите часовой пояс города для правильного времени смен и QR-отметок. Переименование сохраняет связи с сотрудниками и объектами.',
  ),
  '/admin/workers': AdminResource(
    '/admin/workers',
    'Сотрудники',
    [
      ..._workerEditable,
      AdminField('phone', 'Телефон', initial: '+7'),
      AdminField(
        'password',
        'Пароль',
        kind: AdminFieldKind.password,
        minLength: 8,
        maxLength: 128,
      ),
    ],
    editFields: [
      ..._workerEditable,
      AdminField(
        'status',
        'Статус',
        choices: ['ACTIVE', 'BLOCKED'],
        initial: 'ACTIVE',
      ),
    ],
  ),
  '/admin/objects': AdminResource(
    '/admin/objects',
    'Объекты',
    objectFields,
    canCreate: false,
    canDelete: false,
  ),
  '/admin/brigades': AdminResource(
    '/admin/brigades',
    'Бригады',
    _brigadeFields,
    editFields: _brigadeFields,
  ),
  '/admin/assignments': AdminResource(
    '/admin/assignments',
    'Назначения',
    [
      workerField,
      brigadeField,
      AdminField(
        'object_id',
        'Объект',
        source: '/admin/objects',
        required: false,
      ),
    ],
    note: 'Новое назначение завершает предыдущее и сохраняет историю. Для назначения бригаде нужен мастер.',
  ),
  '/admin/schedules': AdminResource('/admin/schedules', 'Расписание', [
    workerField,
    ..._scheduleEditable,
  ], editFields: _scheduleEditable),
  '/admin/attendance': AdminResource('/admin/attendance', 'Посещаемость', [
    workerField,
    AdminField('work_date', 'Дата', kind: AdminFieldKind.date),
    ..._attendanceEditable,
  ], editFields: _attendanceEditable),
  '/admin/work-days': AdminResource(
    '/admin/work-days',
    'Часы и объём',
    [
      workerField,
      objectField,
      brigadeField,
      AdminField('work_date', 'Дата', kind: AdminFieldKind.date),
      ..._workDayEditable,
    ],
    editFields: _workDayEditable,
    note: 'Укажите сотрудника и дату, затем часы или объём в м³ — достаточно одного показателя. Существующий день можно изменить. Для новой записи нужны разрешение на работу и тариф объекта.',
  ),
  '/admin/tariffs': AdminResource(
    '/admin/tariffs',
    'Тарифы',
    [
      objectField,
      AdminField(
        'rate_per_m3',
        'Ставка за м³',
        kind: AdminFieldKind.number,
        min: .01,
      ),
      currencyField,
      AdminField('effective_from', 'Действует с', kind: AdminFieldKind.date),
      AdminField(
        'effective_to',
        'Действует до',
        kind: AdminFieldKind.date,
        required: false,
      ),
    ],
    editFields: [
      AdminField(
        'rate_per_m3',
        'Ставка за м³',
        kind: AdminFieldKind.number,
        min: .01,
      ),
      currencyField,
      AdminField('effective_from', 'Действует с', kind: AdminFieldKind.date),
      AdminField(
        'effective_to',
        'Действует до',
        kind: AdminFieldKind.date,
        required: false,
      ),
    ],
    canDelete: false,
    note: 'Укажите период действия тарифа. Пустое «Действует до» означает бессрочно. Даты включены в период. Уже записанные рабочие дни сохраняют свою ставку.',
  ),
  '/admin/equipment': AdminResource(
    '/admin/equipment',
    'Оборудование',
    [
      AdminField('name', 'Название', maxLength: 255),
      AdminField(
        'price',
        'Цена за единицу',
        kind: AdminFieldKind.number,
        min: 0,
        max: 9999999999.99,
      ),
      currencyField,
      AdminField(
        'photo_url',
        'Фото оборудования',
        required: false,
        maxLength: 128,
      ),
      AdminField(
        'serial_number',
        'Серийный номер',
        required: false,
        maxLength: 128,
      ),
      AdminField(
        'quantity',
        'Начальный остаток',
        kind: AdminFieldKind.integer,
        min: 0,
        max: 1000000,
      ),
    ],
    editFields: [
      AdminField('name', 'Название', maxLength: 255),
      AdminField(
        'price',
        'Цена за единицу',
        kind: AdminFieldKind.number,
        required: false,
        min: 0,
        max: 9999999999.99,
      ),
      currencyField,
      AdminField(
        'photo_url',
        'Фото оборудования',
        required: false,
        maxLength: 128,
      ),
    ],
  ),
  '/admin/equipment/issues': AdminResource(
    '/admin/equipment/issues',
    'Выдача инвентаря',
    [
      workerField,
      AdminField('equipment_id', 'Оборудование', source: '/admin/equipment'),
      AdminField(
        'quantity',
        'Количество',
        kind: AdminFieldKind.integer,
        min: 1,
        max: 1000000,
      ),
      AdminField('issue_date', 'Дата выдачи', kind: AdminFieldKind.date),
    ],
    canDelete: false,
    note:
        'Выданный инвентарь оформляется возвратом. История выдач сохраняется.',
  ),
  '/admin/expenses': AdminResource(
    '/admin/expenses',
    'Расходы',
    _expenseFields,
    editFields: _expenseFields,
    editMethod: 'PUT',
  ),
  '/admin/salary-ledger': AdminResource(
    '/admin/salary-ledger',
    'Зарплата сотрудников',
    [],
    canCreate: false,
    canDelete: false,
    note: 'Изменение зарплаты применяется только после одобрения руководителя. До решения действует прежняя сумма.',
  ),
  '/admin/financial-requests': AdminResource(
    '/admin/financial-requests',
    'Заявки на выплату',
    [
      workerField,
      AdminField(
        'type',
        'Вид выплаты',
        choices: ['SALARY', 'BONUS', 'PENALTY', 'ADVANCE', 'PAYMENT'],
        initial: 'BONUS',
      ),
      AdminField('amount', 'Сумма', kind: AdminFieldKind.number, min: .01),
      currencyField,
      AdminField('period', 'Расчётный месяц', kind: AdminFieldKind.date),
      AdminField('reason', 'Основание', maxLength: 2000),
      AdminField(
        'evidence_url',
        'Доказательство',
        required: false,
        maxLength: 255,
      ),
    ],
    canDelete: false,
    note: 'До одобрения руководителя заявки не влияют на итоговый расчёт. Сумму штрафа укажите без минуса. Можно выбрать любую дату нужного расчётного месяца.',
  ),
  '/admin/change-requests': AdminResource(
    '/admin/change-requests',
    'Изменения профиля',
    [],
    canCreate: false,
    canDelete: false,
  ),
  '/admin/work-authorizations': AdminResource(
    '/admin/work-authorizations',
    'Разрешения на работу',
    _authorizationFields,
    editFields: _authorizationFields,
    canDelete: false,
    note: 'Разрешение можно изменить или отозвать. Отозванные документы сохраняются в истории.',
  ),
};

String adminLabel(String key) =>
    const {
      'iban': 'IBAN',
      'bank_name': 'Банк',
      'account_holder': 'ФИО владельца счёта',
      'revenue_date': 'Дата дохода',
      'attachment_url': 'Документ',
      'expected_amount': 'Текущая сумма',
      'new_amount': 'Новая сумма',
      'request_id': 'Заявка',
      'id': 'Номер записи',
      'full_name': 'ФИО',
      'name': 'Название',
      'user_id': 'Учётная запись',
      'created_by': 'Создал',
      'updated_by': 'Изменил',
      'reviewed_by': 'Рассмотрел',
      'assigned_by': 'Назначил',
      'review_note': 'Комментарий администратора',
      'updated_at': 'Обновлено',
      'archived_at': 'Дата архивирования',
      'total_hours': 'Отработано часов',
      'total_m3': 'Выполнено, м³',
      'worked_days': 'Отработано дней',
      'earned': 'Начислено',
      'paid': 'Выплачено',
      'balance': 'Остаток',
      'returned_by': 'Оформил возврат',
      'phone': 'Телефон',
      'employee_id': 'Табельный номер',
      'city': 'Город',
      'city_name': 'Город',
      'city_id': 'Город',
      'timezone': 'Часовой пояс',
      'role': 'Роль',
      'status': 'Статус',
      'address': 'Адрес',
      'latitude': 'Широта',
      'longitude': 'Долгота',
      'worker_user_id': 'Сотрудник',
      'worker_name': 'Сотрудник',
      'brigade_id': 'Бригада',
      'brigade_name': 'Бригада',
      'object_id': 'Объект',
      'object_name': 'Объект',
      'master_user_id': 'Мастер',
      'work_date': 'Дата',
      'shift_start': 'Начало смены',
      'shift_end': 'Конец смены',
      'check_in': 'Приход',
      'check_out': 'Уход',
      'comment': 'Комментарий',
      'hours': 'Часы',
      'm3': 'Объём, м³',
      'amount': 'Сумма',
      'original_amount': 'Исходная сумма',
      'expected_revision': 'Версия начисления',
      'ledger_entry_id': 'Начисление',
      'currency': 'Валюта',
      'category': 'Категория',
      'expense_date': 'Дата расхода',
      'period': 'Месяц',
      'reason': 'Основание',
      'type': 'Вид выплаты',
      'quantity': 'Количество',
      'available_quantity': 'Доступно',
      'serial_number': 'Серийный номер',
      'price': 'Цена за единицу',
      'equipment_name': 'Оборудование',
      'equipment_id': 'Оборудование',
      'issue_date': 'Дата выдачи',
      'return_date': 'Дата возврата',
      'reference': 'Документ',
      'valid_from': 'Действует с',
      'valid_until': 'Действует до',
      'revoked_at': 'Отозвано',
      'changes': 'Запрошенные изменения',
      'created_at': 'Создано',
      'reviewed_at': 'Рассмотрено',
      'assignment': 'Назначение',
      'hire_date': 'Дата приёма',
      'passport_number': 'Номер документа',
      'birth_date': 'Дата рождения',
      'birth_place': 'Место рождения',
      'gender': 'Пол',
      'iin': 'ИИН',
      'citizenship': 'Гражданство',
      'identity_document_type': 'Тип документа',
      'document_series': 'Серия документа',
      'document_issued_by': 'Кем выдан',
      'document_issue_date': 'Дата выдачи документа',
      'document_expiry_date': 'Срок действия документа',
      'registration_address': 'Адрес регистрации',
      'photo_url': 'Фото',
      'rate_per_m3': 'Тариф за м³',
      'daily_earnings': 'Заработок за день',
      'effective_from': 'Действует с',
      'effective_to': 'Действует до',
      'receipt_url': 'Чек',
      'evidence_url': 'Доказательство',
      'subject': 'Тема',
      'body': 'Сообщение',
    }[key] ??
    key.replaceAll('_', ' ');

String adminValue(Object? value) {
  final translated = const {
    'Lipetsk': 'Липецк',
    'Kursk': 'Курск',
    'Voronezh': 'Воронеж',
    'PASSPORT': 'Паспорт',
    'ID_CARD': 'Удостоверение личности',
    'RESIDENCE_PERMIT': 'Вид на жительство',
    'MALE': 'Мужской',
    'FEMALE': 'Женский',
    'ACTIVE': 'Активен',
    'BLOCKED': 'Заблокирован',
    'ARCHIVED': 'В архиве',
    'PLANNED': 'Запланирован',
    'PAUSED': 'Приостановлен',
    'COMPLETED': 'Завершён',
    'PRESENT': 'Присутствовал',
    'ABSENT': 'Отсутствовал',
    'LATE': 'Опоздал',
    'EXCUSED': 'Уважительная причина',
    'DRAFT': 'Черновик',
    'APPROVED': 'Одобрено',
    'REJECTED': 'Отклонено',
    'PENDING': 'Ожидает решения',
    'PENDING_BOSS': 'У руководителя',
    'CANCELLED': 'Отменено',
    'SALARY': 'Зарплата',
    'SALARY_CHANGE': 'Изменение зарплаты',
    'BONUS': 'Бонус',
    'PENALTY': 'Штраф',
    'ADVANCE': 'Аванс',
    'PAYMENT': 'Выплата',
    'ISSUED': 'Выдано',
    'RETURNED': 'Возвращено',
    'salary': 'Зарплата',
    'bonus': 'Бонус',
    'material': 'Материалы',
    'transport': 'Транспорт',
    'food': 'Питание',
    'accommodation': 'Проживание',
    'equipment': 'Оборудование',
    'fuel': 'Топливо',
    'other': 'Другое',
    'WORKER': 'Работник',
    'MASTER': 'Мастер',
    'ADMIN': 'Администратор',
    'BOSS': 'Руководитель',
    'REVOKED': 'Отозвано',
  }['$value'];
  return translated ?? formatTemporalValue(value);
}
