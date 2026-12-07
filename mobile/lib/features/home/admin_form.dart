import 'package:latlong2/latlong.dart';

import '../maps/address_map_screen.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/localization/date_time_format.dart';

import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/data/auth_repository.dart';
import '../../core/widgets/material_date_picker.dart';
import '../../core/widgets/material_select_field.dart';
import 'admin_resources.dart';
import 'city_timezones.dart';
import 'management_repository.dart';
import 'employee_photo_field.dart';
import 'finance_form_sections.dart';

import 'package:file_picker/file_picker.dart';

String adminError(Object error) {
  if (error is DioException) {
    final body = error.response?.data;
    final detail = body is Map ? body['error'] : null;
    final code = detail is Map ? detail['code'] : null;
    const messages = {
      'stale_expense': 'Расход изменён другим пользователем. Обновите данные и проверьте их заново.',
      'invalid_photo': 'Выберите корректное фото в формате JPG, PNG или WebP.',
      'photo_too_large': 'Фото должно быть не больше 5 МБ.',
      'city_conflict': 'Город с таким названием уже существует.',
      'city_not_found': 'Город не найден. Обновите список.',
      'administrator_conflict': 'Этот телефон уже зарегистрирован.',
      'invalid_phone': 'Введите корректный телефон в международном формате.',
      'invalid_identity_details':
          'Проверьте даты рождения, выдачи и окончания документа.',
      'worker_conflict': 'Телефон или табельный номер уже используется.',
      'invalid_brigade': 'Выберите активную бригаду с назначенным мастером.',
      'assignment_city_mismatch': 'Город не совпадает с действующим назначением. Сначала измените или завершите назначение.',
      'invalid_object_dates':
          'Плановая дата завершения не может быть раньше даты начала.',
      'invalid_master': 'Выберите действующего мастера.',
      'invalid_object': 'Выберите действующий объект.',
      'schedule_conflict': 'У сотрудника уже есть смена на эту дату.',
      'attendance_conflict': 'Посещаемость за эту дату уже записана.',
      'salary_calculation_mismatch':
          'Зарплата изменилась. Рассчитайте сумму повторно.',
      'request_decided': 'Руководитель уже принял решение по заявке.',
      'authorization_revoked': 'Отозванное разрешение нельзя изменить.',
      'change_request_decided': 'По этой заявке уже принято решение.',
      'salary_changed': 'Заработок изменился. Попросите администратора отменить заявку и создать новую.',
      'stale_correction': 'Сумма уже изменена. Закройте форму и заново откройте историю начисления.',
      'correction_conflict':
          'Другой руководитель уже внёс корректировку. Обновите историю.',
      'pending_salary_change':
          'По этой зарплате уже ожидается решение руководителя.',
      'stale_salary_request':
          'Зарплата уже изменилась. Обновите список и создайте новый запрос.',
      'invalid_reason': 'Укажите причину изменения зарплаты.',
      'unchanged_amount': 'Новая сумма должна отличаться от текущей.',
      'ledger_conflict': 'Зарплата за этот период уже начислена.',
    };
    if (messages.containsKey(code)) return messages[code]!;
    if (code == 'validation_error' && detail is Map) {
      final errors = detail['details'];
      if (errors is List) {
        final fields = errors
            .whereType<Map>()
            .map((e) {
              final loc = e['loc'];
              return loc is List && loc.isNotEmpty
                  ? adminLabel('${loc.last}')
                  : 'Поля формы';
            })
            .toSet()
            .join(', ');
        return 'Проверьте поля: $fields. Данные не сохранены.';
      }
    }
    if (error.response?.statusCode == 403) {
      return 'Недостаточно прав для этой операции.';
    }
    if (detail is Map && detail['message'] is String) {
      return 'Не удалось сохранить: ${detail['message']}';
    }
    return 'Не удалось связаться с сервером. Проверьте соединение и повторите.';
  }
  return 'Не удалось выполнить операцию. Повторите попытку.';
}

class AdminForm extends ConsumerStatefulWidget {
  const AdminForm({
    required this.title,
    required this.fields,
    required this.endpoint,
    this.method = 'POST',
    this.initial = const {},
    this.idempotent = false,
    this.lockedFields = const {},
    this.fixedValues = const {},
    this.submitLabel = 'Сохранить',
    this.description,
    super.key,
  });
  final String title;
  final List<AdminField> fields;
  final String endpoint;
  final String method;
  final Map<String, dynamic> initial;
  final bool idempotent;
  final Set<String> lockedFields;
  final Map<String, dynamic> fixedValues;
  final String submitLabel;
  final String? description;

  @override
  ConsumerState<AdminForm> createState() => _AdminFormState();
}

class _AdminFormState extends ConsumerState<AdminForm> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  final _timestampValues = <String, String>{};
  final _selected = <String, String?>{};
  final _options = <String, List<Map<String, dynamic>>>{};
  final _planUnits = <String>{};
  bool _loading = true;
  bool _saving = false;
  bool _calculating = false;
  String? _loadError;
  String? _error;
  String? _requestKey;
  Map<String, dynamic>? _lastPayload;
  Uint8List? _photoBytes;
  MapAddress? _mapAddress;

  String _newKey() => List.generate(
    24,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  @override
  void initState() {
    super.initState();
    _ensureFieldState();
    _initializeForm();
  }

  void _ensureFieldState() {
    for (final field in widget.fields) {
      final value =
          widget.initial[field.key]?.toString() ?? field.initial ?? '';
      if (field.source != null || field.choices != null) {
        _selected.putIfAbsent(field.key, () => value.isEmpty ? null : value);
      } else {
        if (_controllers.containsKey(field.key)) continue;
        if (field.kind == AdminFieldKind.timestamp && value.isNotEmpty) {
          _timestampValues[field.key] = value;
        }
        _controllers[field.key] = TextEditingController(
          text: field.kind == AdminFieldKind.timestamp && value.isNotEmpty
              ? formatDateTimeValue(value)
              : value,
        );
      }
    }
  }

  @override
  void didUpdateWidget(covariant AdminForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureFieldState();
    if (widget.fields != oldWidget.fields) _loadOptions();
  }

  @override
  void reassemble() {
    super.reassemble();
    _ensureFieldState();
  }

  void _initializeForm() {
    final lat = num.tryParse('${widget.initial['latitude']}');
    final lon = num.tryParse('${widget.initial['longitude']}');
    if (lat != null && lon != null && widget.initial['address'] != null) {
      _mapAddress = MapAddress(
        address: '${widget.initial['address']}',
        point: LatLng(lat.toDouble(), lon.toDouble()),
      );
    }
    for (final entry in const {
      'hours': 'planned_hours',
      'm3': 'planned_volume_m3',
    }.entries) {
      if (widget.initial[entry.value] != null) {
        _planUnits.add(entry.key);
      } else if (widget.initial['progress_unit'] == entry.key &&
          widget.initial['planned_quantity'] != null) {
        _planUnits.add(entry.key);
        _controllers[entry.value]?.text =
            '${widget.initial['planned_quantity']}';
      }
    }
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final sources = widget.fields
          .map((f) => f.source)
          .whereType<String>()
          .toSet();
      final loaded = await Future.wait(
        sources.map((source) async {
          final data = await ref.read(managementListProvider(source).future);
          return MapEntry(source, data);
        }),
      );
      if (!mounted) return;
      _options.addEntries(loaded);
      // Worker projections contain the city name rather than city_id.
      if (_selected.containsKey('city_id') && _selected['city_id'] == null) {
        for (final city in _options['/cities'] ?? <Map<String, dynamic>>[]) {
          if (city['name'] == widget.initial['city']) {
            _selected['city_id'] = '${city['id']}';
          }
        }
      }
      setState(() => _loading = false);
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = adminError(error);
        });
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validate(AdminField field, String? input) {
    final value = field.key == 'iban'
        ? (input ?? '').replaceAll(RegExp(r'\s'), '').toUpperCase()
        : input?.trim() ?? '';
    if (value.isEmpty) return field.required ? 'Заполните поле' : null;
    if ((field.key == 'planned_hours' || field.key == 'planned_volume_m3') &&
        !RegExp(r'^\d+([.,]\d{1,2})?$').hasMatch(value)) {
      return 'Введите положительное число, не более двух знаков после запятой';
    }
    if (field.key == 'iin' && !RegExp(r'^[0-9]{12}$').hasMatch(value)) {
      return 'ИИН должен содержать 12 цифр';
    }
    if (field.key == 'iban') {
      return value.length > 80 ? 'Максимум 80 символов' : null;
    }
    if (field.key == 'phone' && !RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(value)) {
      return 'Введите номер в формате +77001234567';
    }
    if (field.minLength != null && value.length < field.minLength!) {
      return 'Минимум ${field.minLength} символов';
    }
    if (field.maxLength != null && value.length > field.maxLength!) {
      return 'Максимум ${field.maxLength} символов';
    }
    if (field.kind == AdminFieldKind.number ||
        field.kind == AdminFieldKind.integer) {
      final n = num.tryParse(value.replaceAll(',', '.'));
      if (n == null || !n.isFinite) return 'Введите число';
      if (field.kind == AdminFieldKind.integer && n != n.roundToDouble()) {
        return 'Введите целое число';
      }
      if (field.kind == AdminFieldKind.number &&
          !RegExp(r'^\d+(?:[.,]\d{1,2})?$').hasMatch(value)) {
        return 'Допустимо до двух знаков после запятой';
      }
      if (field.min != null && n < field.min!) {
        return 'Минимальное значение: ${field.min}';
      }
      if (field.max != null && n > field.max!) {
        return 'Максимальное значение: ${field.max}';
      }
    }
    if (field.kind == AdminFieldKind.date) {
      final date = DateTime.tryParse(value);
      if (date == null ||
          !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) ||
          date.toIso8601String().substring(0, 10) != value) {
        return 'Дата в формате ГГГГ-ММ-ДД';
      }
      if (field.key == 'birth_date' && date.isAfter(DateTime.now())) {
        return 'Дата рождения не может быть в будущем';
      }
      final issue = DateTime.tryParse(
        _controllers['document_issue_date']?.text ?? '',
      );
      final birth = DateTime.tryParse(_controllers['birth_date']?.text ?? '');
      if (field.key == 'document_expiry_date' &&
          issue != null &&
          date.isBefore(issue)) {
        return 'Срок действия не может быть раньше даты выдачи';
      }
      if (field.key == 'document_issue_date' &&
          birth != null &&
          date.isBefore(birth)) {
        return 'Дата выдачи не может быть раньше даты рождения';
      }
    }
    if (field.kind == AdminFieldKind.time &&
        !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d)?$').hasMatch(value)) {
      return 'Время в формате ЧЧ:ММ';
    }
    if (field.kind == AdminFieldKind.timestamp &&
        (DateTime.tryParse(_timestampValues[field.key] ?? value) == null ||
            !(_timestampValues[field.key] ?? value).contains('T'))) {
      return 'Например: 2026-10-21T08:00:00+05:00';
    }
    if (field.key.endsWith('_url')) {
      final uri = Uri.tryParse(value);
      if (uri == null ||
          !['https', 'http'].contains(uri.scheme) ||
          uri.host.isEmpty) {
        return 'Введите ссылку https://…';
      }
    }
    return null;
  }

  Future<void> _pickDate(AdminField field) async {
    final initial =
        DateTime.tryParse(_controllers[field.key]!.text) ?? DateTime.now();
    final historical =
        field.key == 'birth_date' || field.key.startsWith('document_');
    final earliest = DateTime(historical ? 1900 : 2000);
    final latest = field.key == 'birth_date'
        ? DateTime.now()
        : DateTime(2100, 12, 31);
    final picked = await showMaterialDatePicker(
      context,
      initialDate: initial.isBefore(earliest) || initial.isAfter(latest)
          ? latest
          : initial,
      firstDate: earliest,
      lastDate: latest,
    );
    if (picked != null) {
      _controllers[field.key]!.text = picked.toIso8601String().substring(0, 10);
    }
  }

  Future<void> _pickTime(AdminField field) async {
    final parts = _controllers[field.key]!.text.split(':');
    final initial = parts.length >= 2
        ? TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 8,
            minute: int.tryParse(parts[1]) ?? 0,
          )
        : TimeOfDay.now();
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      _controllers[field.key]!.text =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _pickTimestamp(AdminField field) async {
    final controller = _controllers[field.key]!;
    final parsed = DateTime.tryParse(
      _timestampValues[field.key] ?? controller.text,
    )?.toLocal();
    final initial = parsed ?? DateTime.now();
    final date = await showMaterialDatePicker(
      context,
      initialDate: initial.year >= 2000 && initial.year <= 2100
          ? initial
          : DateTime.now(),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return;
    final value = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    final iso = _isoWithOffset(value);
    _timestampValues[field.key] = iso;
    controller.text = formatDateTimeValue(iso);
  }

  String _isoWithOffset(DateTime value) {
    final offset = value.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final absolute = offset.abs();
    final hours = absolute.inHours.toString().padLeft(2, '0');
    final minutes = (absolute.inMinutes % 60).toString().padLeft(2, '0');
    final local = value.toIso8601String().substring(0, 16);
    return '$local:00$sign$hours:$minutes';
  }

  Future<void> _pickTemporal(AdminField field) => switch (field.kind) {
    AdminFieldKind.date => _pickDate(field),
    AdminFieldKind.time => _pickTime(field),
    AdminFieldKind.timestamp => _pickTimestamp(field),
    _ => Future.value(),
  };

  Future<void> _calculateSalary() async {
    final worker = _selected['worker_user_id'];
    final period = _controllers['period']!.text.trim();
    if (worker == null ||
        _validate(
              const AdminField('period', 'Месяц', kind: AdminFieldKind.date),
              period,
            ) !=
            null) {
      setState(() => _error = 'Выберите сотрудника и дату расчётного месяца.');
      return;
    }
    setState(() {
      _calculating = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(apiClientProvider)
          .dio
          .get<Map<String, dynamic>>(
            '/admin/payroll/calculation',
            queryParameters: {
              'worker_user_id': worker,
              'period': period,
              'currency': _selected['currency'],
            },
          );
      if (mounted) {
        setState(
          () => _controllers['amount']!.text =
              '${result.data!['proposed_salary']}',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = adminError(error));
    } finally {
      if (mounted) setState(() => _calculating = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (widget.endpoint.startsWith('/admin/tariffs')) {
      final start = DateTime.tryParse(
        _controllers['effective_from']?.text ?? '',
      );
      final end = DateTime.tryParse(_controllers['effective_to']?.text ?? '');
      if (start != null && end != null && end.isBefore(start)) {
        setState(
          () => _error = 'Дата окончания не может быть раньше даты начала',
        );
        return;
      }
    }
    final workDay = widget.endpoint.startsWith('/admin/work-days');
    if (workDay) {
      final hours =
          double.tryParse(
            (_controllers['hours']?.text ?? '').replaceAll(',', '.'),
          ) ??
          0;
      final volume =
          double.tryParse(
            (_controllers['m3']?.text ?? '').replaceAll(',', '.'),
          ) ??
          0;
      if (hours <= 0 && volume <= 0) {
        setState(() => _error = 'Укажите часы или объём больше нуля');
        return;
      }
    }
    final payload = <String, dynamic>{...widget.fixedValues};
    for (final field in widget.fields) {
      if (field.key == 'progress_unit') continue;
      if ((field.key == 'planned_hours' && !_planUnits.contains('hours')) ||
          (field.key == 'planned_volume_m3' && !_planUnits.contains('m3'))) {
        payload[field.key] = null;
        continue;
      }
      final text = _controllers[field.key]?.text;
      final raw = field.kind == AdminFieldKind.timestamp
          ? _timestampValues[field.key] ?? text
          : text ?? _selected[field.key];
      final value = field.kind == AdminFieldKind.password
          ? raw ?? ''
          : raw?.trim() ?? '';
      if (value.isEmpty) {
        if (workDay && (field.key == 'hours' || field.key == 'm3')) {
          payload[field.key] = '0';
          continue;
        }
        if (widget.method != 'POST' && widget.initial[field.key] != null) {
          payload[field.key] = null;
        }
        continue;
      }
      payload[field.key] = field.kind == AdminFieldKind.integer
          ? num.parse(value.replaceAll(',', '.')).toInt()
          : field.kind == AdminFieldKind.number
          ? value.replaceAll(',', '.')
          : value;
      if (field.key == 'iban') {
        payload[field.key] = value.replaceAll(RegExp(r'\s'), '').toUpperCase();
      }
    }
    if (_controllers.containsKey('planned_hours')) {
      payload['progress_unit'] = null;
      payload['planned_quantity'] = null;
    }
    if (_controllers.containsKey('address')) {
      payload['latitude'] = _mapAddress?.point.latitude;
      payload['longitude'] = _mapAddress?.point.longitude;
    }
    if (payload['valid_from'] != null &&
        '${payload['valid_until']}'.compareTo('${payload['valid_from']}') < 0) {
      setState(
        () => _error = 'Дата окончания не может быть раньше даты начала.',
      );
      return;
    }
    if (payload['shift_start'] != null &&
        payload['shift_start'] == payload['shift_end']) {
      setState(() => _error = 'Начало и конец смены должны различаться.');
      return;
    }
    if (payload['check_in'] != null &&
        payload['check_out'] != null &&
        !DateTime.parse(payload['check_out'])
            .isAfter(DateTime.parse(payload['check_in']))) {
      setState(() => _error = 'Уход должен быть позже прихода.');
      return;
    }
    if (widget.idempotent &&
        (_lastPayload == null ||
            payload.toString() != _lastPayload.toString())) {
      _requestKey = _newKey();
      _lastPayload = Map.of(payload);
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_photoBytes != null) {
        final isObjectPhoto =
            widget.endpoint.startsWith('/boss/objects/') ||
            widget.endpoint.startsWith('/admin/objects/');
        final response = await ref
            .read(apiClientProvider)
            .dio
            .post<Map<String, dynamic>>(
              isObjectPhoto
                  ? '${widget.endpoint}/photo'
                  : widget.endpoint.startsWith('/admin/equipment')
                  ? '/admin/equipment-photos'
                  : '/admin/worker-photos',
              data: FormData.fromMap({
                'file': MultipartFile.fromBytes(
                  _photoBytes!,
                  filename: 'photo',
                ),
              }),
            );
        if (!mounted) return;
        final url = response.data!['photo_url'] as String;
        _controllers['photo_url']!.text = url;
        _photoBytes = null;
        if (!isObjectPhoto) payload['photo_url'] = url;
      }
      final isObjectPhoto =
          widget.endpoint.startsWith('/boss/objects/') ||
          widget.endpoint.startsWith('/admin/objects/');
      if (isObjectPhoto) {
        final removed =
            widget.initial['photo_url'] != null &&
            _controllers['photo_url']!.text.isEmpty;
        payload.remove('photo_url');
        if (removed) {
          await ref
              .read(apiClientProvider)
              .dio
              .delete('${widget.endpoint}/photo');
        }
      }
      await ref
          .read(apiClientProvider)
          .dio
          .request<dynamic>(
            widget.endpoint,
            data: payload,
            options: Options(
              method: widget.method,
              headers: {if (widget.idempotent) 'Idempotency-Key': _requestKey},
            ),
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = adminError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickAddress() async {
    final city = (_options['/cities'] ?? [])
        .where((item) => '${item['id']}' == _selected['city_id'])
        .firstOrNull;
    final address = _controllers['address']!.text.trim();
    final chosen = await Navigator.push<MapAddress>(
      context,
      MaterialPageRoute(
        builder: (_) => AddressMapScreen(
          initial: _mapAddress,
          query: address.isNotEmpty ? address : '${city?['name'] ?? ''}',
        ),
      ),
    );
    if (chosen != null && mounted) {
      setState(() {
        _mapAddress = chosen;
        _controllers['address']!.text = chosen.address;
      });
    }
  }

  Future<void> _pickAttachment(String fieldKey) async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      );
      if (file == null || !mounted) return;
      setState(() {
        _saving = true;
        _error = null;
      });
      final bytes = await file.readAsBytes();
      if (bytes.length > 10 * 1024 * 1024) {
        throw StateError('Файл не должен превышать 10 МБ');
      }
      final response = await ref
          .read(apiClientProvider)
          .dio
          .post<Map<String, dynamic>>(
            fieldKey == 'evidence_url'
                ? '/finance/evidence'
                : '/finance/receipts',
            data: FormData.fromMap({
              'file': MultipartFile.fromBytes(bytes, filename: file.name),
            }),
          );
      if (mounted) {
        setState(
          () => _controllers[fieldKey]!.text = response.data!['url'] as String,
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () =>
              _error = error is StateError ? error.message : adminError(error),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(AdminField field) {
    if (field.key == 'receipt_url' ||
        field.key == 'attachment_url' ||
        field.key == 'evidence_url') {
      final receipt = field.key == 'receipt_url';
      final evidence = field.key == 'evidence_url';
      final attached = _controllers[field.key]!.text.isNotEmpty;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            key: Key(
              evidence
                  ? 'upload_evidence'
                  : receipt
                  ? 'upload_receipt'
                  : 'upload_document',
            ),
            onPressed: _saving ? null : () => _pickAttachment(field.key),
            icon: Icon(attached ? LucideIcons.fileCheck : LucideIcons.upload),
            label: AppText(
              evidence
                  ? (attached
                        ? 'Заменить доказательство'
                        : 'Загрузить доказательство (необязательно)')
                  : receipt
                  ? (attached ? 'Заменить чек' : 'Загрузить чек')
                  : (attached ? 'Заменить документ' : 'Загрузить документ'),
            ),
          ),
          if (attached)
            Row(
              children: [
                Expanded(
                  child: AppText(
                    evidence
                        ? 'Доказательство прикреплено'
                        : receipt
                        ? 'Чек прикреплён'
                        : 'Документ прикреплён',
                  ),
                ),
                IconButton(
                  tooltip: tr(context, 'Удалить'),
                  onPressed: _saving
                      ? null
                      : () => setState(() => _controllers[field.key]!.clear()),
                  icon: const Icon(LucideIcons.x),
                ),
              ],
            ),
          const AppText('PDF, JPG, PNG или WebP · до 10 МБ'),
        ],
      );
    }
    final disabled =
        widget.lockedFields.contains(field.key) ||
        _saving ||
        _calculating ||
        (widget.method != 'POST' && field.key == 'worker_user_id');
    final decoration = InputDecoration(
      labelText: '${field.label}${field.required ? ' *' : ''}',
    ).localized(context);
    if ((field.key == 'planned_hours' && !_planUnits.contains('hours')) ||
        (field.key == 'planned_volume_m3' && !_planUnits.contains('m3'))) {
      return const SizedBox.shrink();
    }
    if (field.key == 'progress_unit') {
      return FormField<String>(
        validator: (_) =>
            _planUnits.isEmpty ? tr(context, 'Выберите значение') : null,
        builder: (state) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(field.label),
            Row(
              children: [
                for (final option in const {
                  'hours': 'Час',
                  'm3': 'Куб',
                }.entries)
                  Expanded(
                    child: CheckboxListTile(
                      key: ValueKey('progress_unit_${option.key}'),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: AppText(option.value),
                      value: _planUnits.contains(option.key),
                      onChanged: disabled
                          ? null
                          : (checked) {
                              setState(() {
                                if (checked == true) {
                                  _planUnits.add(option.key);
                                } else {
                                  _planUnits.remove(option.key);
                                }
                              });
                              state.didChange(_planUnits.join(','));
                            },
                    ),
                  ),
              ],
            ),
            if (state.hasError)
              Text(
                state.errorText!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      );
    }
    if (field.key == 'photo_url') {
      final isObject =
          widget.endpoint.startsWith('/boss/objects/') ||
          widget.endpoint.startsWith('/admin/objects/');
      return EmployeePhotoField(
        circular: !isObject && !widget.endpoint.startsWith('/admin/equipment'),
        label: field.label,
        icon: isObject
            ? LucideIcons.building2
            : widget.endpoint.startsWith('/admin/equipment')
            ? LucideIcons.hardHat
            : LucideIcons.user,
        controller: _controllers[field.key]!,
        bytes: _photoBytes,
        enabled: !disabled,
        onChanged: (bytes) => setState(() => _photoBytes = bytes),
      );
    }
    if (field.key == 'address') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _controllers[field.key],
            enabled: !disabled,
            minLines: 1,
            maxLines: 3,
            decoration: decoration,
            onChanged: (_) => setState(() => _mapAddress = null),
            validator: localizedValidator(
              context,
              (value) => _validate(field, value),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: disabled ? null : _pickAddress,
              icon: const Icon(LucideIcons.mapPin, size: 18),
              label: AppText(
                _mapAddress == null
                    ? 'Выбрать на карте'
                    : 'Изменить точку на карте',
              ),
            ),
          ),
        ],
      );
    }
    if (field.key == 'timezone') {
      final current = _controllers[field.key]!.text;
      final choices = {...cityTimezones};
      // Preserve an existing IANA zone even if it is outside the common list.
      if (current.isNotEmpty) choices.putIfAbsent(current, () => current);
      return MaterialSelectField<String>(
        key: ValueKey('timezone:$current'),
        initialValue: current.isEmpty ? null : current,
        decoration: decoration,
        items: [
          for (final option in choices.entries)
            DropdownMenuItem(value: option.key, child: Text(option.value)),
        ],
        onChanged: disabled
            ? null
            : (value) {
                if (value != null) {
                  setState(() => _controllers[field.key]!.text = value);
                }
              },
        validator: localizedValidator(
          context,
          (value) =>
              value == null || value.isEmpty ? 'Выберите значение' : null,
        ),
      );
    }
    if (field.source != null || field.choices != null) {
      final options =
          field.choices?.map((v) => MapEntry(v, adminValue(v))).toList() ??
          (_options[field.source] ?? [])
              .map(
                (item) => MapEntry(
                  '${item['id']}',
                  '${item['full_name'] ?? item['name']}${field.source == '/admin/authorization-employees' ? ' · ${item['role'] == 'MASTER' ? 'Мастер' : 'Работник'}' : ''}${item['employee_id'] == null ? '' : ' · ${item['employee_id']}'}',
                ),
              )
              .toList();
      final current = _selected[field.key];
      final known = options.any((o) => o.key == current);
      return MaterialSelectField<String>(
        key: ValueKey('${field.key}:$current'),
        initialValue: known ? current : null,
        isExpanded: true,
        decoration: decoration,
        items: [
          if (!field.required)
            const DropdownMenuItem(value: '', child: AppText('Не указано')),
          for (final option in options)
            DropdownMenuItem(
              value: option.key,
              child: AppText(option.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: disabled
            ? null
            : (value) => setState(() => _selected[field.key] = value),
        validator: localizedValidator(
          context,
          (value) => field.required && (value == null || value.isEmpty)
              ? 'Выберите значение'
              : null,
        ),
      );
    }
    final temporal = switch (field.kind) {
      AdminFieldKind.date ||
      AdminFieldKind.time ||
      AdminFieldKind.timestamp => true,
      _ => false,
    };
    return TextFormField(
      controller: _controllers[field.key],
      enabled: !disabled,
      readOnly: temporal,
      showCursor: !temporal,
      onTap: disabled || !temporal ? null : () => _pickTemporal(field),
      obscureText: field.kind == AdminFieldKind.password,
      keyboardType: field.key == 'iin'
          ? TextInputType.number
          : field.kind == AdminFieldKind.number ||
                field.kind == AdminFieldKind.integer
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : TextInputType.text,
      decoration: decoration.copyWith(
        helperText: temporal
            ? field.kind == AdminFieldKind.timestamp
                  ? 'Выберите дату и время'
                  : field.kind == AdminFieldKind.date
                  ? 'Выберите дату в календаре'
                  : 'Выберите время'
            : null,
        suffixIcon: temporal
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!field.required &&
                      _controllers[field.key]!.text.isNotEmpty)
                    IconButton(
                      tooltip: tr(context, 'Очистить'),
                      onPressed: disabled
                          ? null
                          : () => setState(() {
                              _controllers[field.key]!.clear();
                              _timestampValues.remove(field.key);
                            }),
                      icon: const Icon(LucideIcons.x),
                    ),
                  IconButton(
                    tooltip: tr(
                      context,
                      field.kind == AdminFieldKind.time
                          ? 'Выбрать время'
                          : field.kind == AdminFieldKind.timestamp
                          ? 'Выбрать дату и время'
                          : 'Выбрать дату',
                    ),
                    onPressed: disabled ? null : () => _pickTemporal(field),
                    icon: Icon(
                      field.kind == AdminFieldKind.time
                          ? LucideIcons.clock
                          : field.kind == AdminFieldKind.timestamp
                          ? LucideIcons.calendarCheck
                          : LucideIcons.calendarDays,
                    ),
                  ),
                ],
              )
            : null,
      ),
      validator: localizedValidator(
        context,
        (value) => _validate(field, value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(title: AppText(widget.title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _loadError != null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppText(_loadError!),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadOptions,
                      child: const AppText('Повторить загрузку'),
                    ),
                  ],
                )
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      if (widget.description != null) ...[
                        AppText(widget.description!),
                        const SizedBox(height: 20),
                      ],
                      if (RegExp(r'/(revenues|expenses)(/[^/]+)?$')
                          .hasMatch(widget.endpoint))
                        FinanceFormSections(
                          fields: widget.fields,
                          fieldBuilder: _field,
                        )
                      else
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Theme(
                            data: Theme.of(context).copyWith(
                              inputDecorationTheme: Theme.of(context)
                                  .inputDecorationTheme,
                            ),
                            child: Column(
                              children: [
                                for (final field in widget.fields)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: _field(field),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
                      if (widget.idempotent &&
                          _selected['type'] == 'SALARY') ...[
                        OutlinedButton.icon(
                          onPressed: _saving || _calculating
                              ? null
                              : _calculateSalary,
                          icon: const Icon(LucideIcons.calculator),
                          label: AppText(
                            _calculating ? 'Расчёт…' : 'Рассчитать зарплату',
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (_error != null) ...[
                        AppText(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      FilledButton(
                        onPressed: _saving || _calculating ? null : _save,
                        child: AppText(
                          _saving ? 'Сохранение…' : widget.submitLabel,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.pop(context),
                        child: const AppText('Отмена'),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    ),
  );
}
