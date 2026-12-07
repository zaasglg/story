import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/localization/localized_widgets.dart';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app/theme.dart';
import '../auth/data/auth_repository.dart';
import 'attendance_screen.dart';
import 'shift_scan_result_card.dart';

typedef PassCameraBuilder = Widget Function(ValueChanged<String> onDetected);

class PassScannerScreen extends ConsumerStatefulWidget {
  const PassScannerScreen({this.cameraBuilder, this.master = false, super.key});
  final bool master;
  final PassCameraBuilder? cameraBuilder;

  @override
  ConsumerState<PassScannerScreen> createState() => _PassScannerScreenState();
}

class _PassScannerScreenState extends ConsumerState<PassScannerScreen>
    with WidgetsBindingObserver {
  final _code = TextEditingController();
  bool _recordShift = false;
  bool _camera = false;
  int _cameraRun = 0;
  bool _busy = false;
  bool _latched = false;
  Map<String, dynamic>? _result;
  DateTime? _checkedAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    _recordShift = widget.master;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled) {
      _camera = false;
      _cameraRun++;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _camera && mounted) {
      setState(() => _camera = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _code.dispose();
    super.dispose();
  }

  void _reset() => setState(() {
    _latched = false;
    _result = null;
    _checkedAt = null;
    _error = null;
    _camera = false;
    _code.clear();
  });

  Future<void> _scan(String raw) async {
    if (_busy || _latched) return;
    final code = raw.trim();
    if (!RegExp(r'^[A-Za-z0-9_-]{20,128}$').hasMatch(code)) {
      setState(() {
        _error = 'Это не код пропуска Atlas Holding. Отсканируйте QR из раздела «Рұқсат» сотрудника.';
        _camera = false;
      });
      return;
    }
    // Latch before the first await: a camera can emit the same code on many frames.
    setState(() {
      _busy = true;
      _latched = true;
      _camera = false;
      _result = null;
      _checkedAt = null;
      _error = null;
      _code.clear();
    });
    try {
      final response = await ref
          .read(apiClientProvider)
          .dio
          .post<Map<String, dynamic>>(
            _recordShift
                ? (widget.master ? '/master/shift-scans' : '/admin/shift-scans')
                : '/admin/pass-scans',
            data: {'qr_payload': code},
            options: Options(
              sendTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
            ),
          );
      if (!mounted) return;
      final result = response.data;
      if (result == null ||
          !['ACTIVE', 'BLOCKED'].contains(result['status']) ||
          result['full_name'] is! String ||
          (_recordShift &&
              !['WORKING', 'FINISHED'].contains(result['state']))) {
        setState(
          () => _error = 'Ответ сервера не удалось проверить. Допуск не подтверждён. Получите новый QR.',
        );
      } else {
        if (_recordShift) ref.invalidate(attendancePageProvider);
        setState(() {
          _result = result;
          _checkedAt = DateTime.now();
        });
      }
    } on DioException catch (error) {
      if (!mounted) return;
      final body = error.response?.data;
      final detail = body is Map ? body['error'] : null;
      final code = detail is Map ? detail['code'] : null;
      setState(
        () => _error = switch (code) {
          'shift_already_started' => 'Приход уже записан.',
          'shift_scan_too_soon' => 'Приход уже учтён. Для защиты от случайного ухода повторная отметка доступна через 2 минуты после прихода.',
          'shift_not_started' => 'Открытой смены нет. Сначала запишите приход.',
          'shift_conflict' => 'Запись смены уже существует или была изменена. Обратитесь к администратору.',
          'shift_assignment_required' => 'Работнику нужна действующая бригада.',
          'shift_access_blocked' =>
            'Допуск к работе отсутствует. Приход не записан.',
          'employee_on_leave' => 'У сотрудника оформлен отпуск, больничный или выходной. Обратитесь к администратору.',
          'invalid_pass_token' || 'pass_token_used' => 'QR недействителен, истёк или уже использован. Попросите сотрудника обновить пропуск.',
          _ when error.response?.statusCode == 403 =>
            'Нет доступа к этому работнику или действию.',
          _ when error.response?.statusCode == 401 =>
            'Сеанс завершён. Войдите в приложение заново.',
          _ => 'Проверка не подтверждена. Проверьте соединение и попросите новый QR: прежний код мог быть уже использован.',
        },
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Проверка не подтверждена. Попросите сотрудника обновить QR.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _cameraView() {
    final run = _cameraRun;
    void onDetected(String value) {
      if (mounted && _camera && run == _cameraRun) _scan(value);
    }

    if (widget.cameraBuilder != null) return widget.cameraBuilder!(onDetected);
    if (!kIsWeb &&
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        ].contains(defaultTargetPlatform)) {
      return const _CameraMessage(
        'Камера на этой платформе не поддерживается. Используйте вставку кода.',
      );
    }
    return MobileScanner(
      onDetect: (capture) {
        for (final barcode in capture.barcodes) {
          if (barcode.format == BarcodeFormat.qrCode &&
              barcode.rawValue != null) {
            onDetected(barcode.rawValue!);
            break;
          }
        }
      },
      errorBuilder: (context, error) => _CameraMessage(
        error.errorCode == MobileScannerErrorCode.permissionDenied
            ? 'Доступ к камере запрещён. Разрешите его в настройках устройства или браузера либо вставьте код вручную.'
            : 'Камера недоступна. Проверьте разрешения и наличие камеры. В браузере используйте HTTPS или localhost. Можно вставить код вручную.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText(
                widget.master ? 'Учёт смен по QR' : 'Проверка пропуска',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 10),
              AppText(
                'Попросите сотрудника открыть QR-пропуск. Код действует две минуты и используется один раз.',
                style: TextStyle(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              if (!_latched) ...[
                if (!widget.master)
                  SwitchListTile(
                    title: const AppText('Записать приход или уход'),
                    value: _recordShift,
                    onChanged: (value) => setState(() => _recordShift = value),
                  ),
                if (_recordShift)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 16),
                    child: AppText(
                      'Приход или уход определяется автоматически. Повторная отметка в первые 2 минуты после прихода не закроет смену.',
                    ),
                  ),
                if (_camera) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: SizedBox(height: 300, child: _cameraView()),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _camera = false),
                    icon: const Icon(LucideIcons.videoOff),
                    label: const AppText('Остановить камеру'),
                  ),
                ] else
                  FilledButton.icon(
                    onPressed: () => setState(() {
                      _camera = true;
                      _cameraRun++;
                      _error = null;
                    }),
                    icon: const Icon(LucideIcons.scanQrCode),
                    label: const AppText('Сканировать камерой'),
                  ),
                const SizedBox(height: 24),
                TextField(
                  controller: _code,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Код пропуска',
                    hintText: 'Вставьте скопированный код',
                    prefixIcon: Icon(LucideIcons.keyRound),
                  ).localized(context),
                  onSubmitted: _scan,
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => _scan(_code.text),
                  child: const AppText('Проверить код'),
                ),
              ],
              if (_busy)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Column(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      AppText('Проверяем допуск…'),
                    ],
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Semantics(
                    liveRegion: true,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  LucideIcons.circleAlert,
                                  color: Theme.of(context).colorScheme.error,
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: AppText(
                                    'Допуск не подтверждён',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            AppText(_error!),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (_result != null) ...[
                Semantics(
                  liveRegion: true,
                  child: _ScanResult(data: _result!, checkedAt: _checkedAt!),
                ),
              ],
              if (_latched && !_busy) ...[
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _reset,
                  icon: const Icon(LucideIcons.scanQrCode),
                  label: const AppText('Следующий пропуск'),
                ),
              ],
            ],
          ),
        ),
      ),
    ],
  );
}

class _CameraMessage extends StatelessWidget {
  const _CameraMessage(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.outlineVariant,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.cameraOff, size: 36),
            const SizedBox(height: 14),
            AppText(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}

class _ScanResult extends StatelessWidget {
  const _ScanResult({required this.data, required this.checkedAt});
  final Map<String, dynamic> data;
  final DateTime checkedAt;
  @override
  Widget build(BuildContext context) {
    if (data['state'] == 'WORKING' || data['state'] == 'FINISHED') {
      return ShiftScanResultCard(data: data);
    }
    final allowed = data['status'] == 'ACTIVE';
    final successful = allowed || data['state'] == 'FINISHED';
    final color = successful
        ? AppColors.tertiary
        : Theme.of(context).colorScheme.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  successful ? LucideIcons.circleCheck : LucideIcons.ban,
                  size: 34,
                  color: color,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppText(
                    data['state'] == 'FINISHED'
                        ? 'Уход записан'
                        : data['state'] == 'WORKING'
                        ? 'Приход записан'
                        : allowed
                        ? 'Допуск разрешён'
                        : 'Допуск заблокирован',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(color: color),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            AppText(
              '${data['full_name']}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            for (final field in const {
              'employee_id': 'Табельный номер',
              'city': 'Город',
              'brigade': 'Бригада',
            }.entries)
              if (data[field.key] != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppText('${field.value}: ${data[field.key]}'),
                ),
            if (!allowed && data['state'] == null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: AppText(
                  'Действующий допуск отсутствует либо сотрудник заблокирован. Вход не разрешён.',
                ),
              ),
            if (data['issued_equipment'] is List &&
                (data['issued_equipment'] as List).isNotEmpty) ...[
              const SizedBox(height: 16),
              const AppText(
                'Выданный инвентарь',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              for (final item
                  in (data['issued_equipment'] as List).whereType<Map>())
                AppText('${item['name']} × ${item['quantity']}'),
            ],
            const SizedBox(height: 18),
            AppText(
              'Проверено в ${checkedAt.hour.toString().padLeft(2, '0')}:${checkedAt.minute.toString().padLeft(2, '0')}. Код использован.',
              style: TextStyle(color: AppColors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
