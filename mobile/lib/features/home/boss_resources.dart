import 'admin_resources.dart';

const bossObjectField = AdminField(
  'object_id',
  'Объект',
  source: '/boss/objects',
  required: false,
);
const _revenueFields = [
  cityField,
  bossObjectField,
  AdminField('revenue_date', 'Дата дохода', kind: AdminFieldKind.date),
  AdminField('amount', 'Сумма', kind: AdminFieldKind.number, min: .01),
  currencyField,
  AdminField('category', 'Категория', maxLength: 128),
  commentField,
  AdminField(
    'attachment_url',
    'Ссылка на документ',
    required: false,
    maxLength: 2048,
  ),
];
const _bossExpenseFields = [
  AdminField('recipient', 'Получатель', required: false, maxLength: 255),
  AdminField(
    'change_reason',
    'Причина операции',
    minLength: 3,
    maxLength: 2000,
  ),
  cityField,
  bossObjectField,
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
const _bankFields = [
  AdminField('name', 'Название счёта', maxLength: 255),
  AdminField('iban', 'IBAN', minLength: 1, maxLength: 80),
];

const bossResources = <String, AdminResource>{
  '/boss/objects': AdminResource(
    '/boss/objects',
    'Объекты',
    objectFields,
    editFields: objectEditFields,
  ),
  '/boss/revenues': AdminResource(
    '/boss/revenues',
    'Доходы',
    _revenueFields,
    editFields: _revenueFields,
    editMethod: 'PUT',
    note: 'В отчёт входят только подтверждённые доходы. После изменения запись нужно подтвердить повторно.',
  ),
  '/boss/expenses': AdminResource(
    '/boss/expenses',
    'Расходы',
    _bossExpenseFields,
    editFields: _bossExpenseFields,
    editMethod: 'PUT',
    note: 'Подтвердите расход, чтобы включить его в отчёт. Изменение снимает подтверждение.',
  ),
  '/boss/bank-accounts': AdminResource(
    '/boss/bank-accounts',
    'Банковские счета компании',
    _bankFields,
    editFields: _bankFields,
    editMethod: 'PUT',
  ),
  '/boss/personal-bank-accounts': AdminResource(
    '/boss/personal-bank-accounts',
    'Личные банковские счета',
    [
      AdminField('name', 'Название счёта', maxLength: 255),
      AdminField('bank_name', 'Банк', maxLength: 255),
      AdminField('iban', 'IBAN', minLength: 1, maxLength: 80),
      AdminField('account_holder', 'ФИО владельца счёта', maxLength: 255),
    ],
    editFields: [
      AdminField('name', 'Название счёта', maxLength: 255),
      AdminField('bank_name', 'Банк', maxLength: 255),
      AdminField('iban', 'IBAN', minLength: 1, maxLength: 80),
      AdminField('account_holder', 'ФИО владельца счёта', maxLength: 255),
    ],
    editMethod: 'PUT',
    note: 'Доступно только вам. Администратор и другие сотрудники не видят эти реквизиты.',
  ),
  '/boss/pending-approvals': AdminResource(
    '/boss/pending-approvals',
    'Согласование выплат',
    [],
    canCreate: false,
    canDelete: false,
    note: 'Проверьте сотрудника, сумму, валюту, месяц и основание. Одобрение добавляет запись в реестр начислений.',
  ),
  '/boss/ledger': AdminResource(
    '/boss/ledger',
    'Начисления',
    [],
    canCreate: false,
    canDelete: false,
    note: 'В списке показаны исходные начисления. Актуальная сумма и все изменения доступны через «История / корректировка». Нулевая корректировка отменяет сумму, сохраняя историю.',
  ),
};
