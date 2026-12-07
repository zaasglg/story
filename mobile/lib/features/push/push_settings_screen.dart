import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/localization/localized_widgets.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'push_service.dart';

class PushSettingsScreen extends ConsumerStatefulWidget {
  const PushSettingsScreen({super.key});
  @override
  ConsumerState<PushSettingsScreen> createState() => _PushSettingsScreenState();
}

class _PushSettingsScreenState extends ConsumerState<PushSettingsScreen> {
  bool _busy = false;
  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(pushServiceProvider);
    final status =
        ref.watch(pushStatusProvider).asData?.value ?? service.status;
    final text = switch (status) {
      PushStatus.unconfigured =>
        'Push-уведомления пока не настроены для этой версии приложения.',
      PushStatus.ready => 'Включите уведомления, чтобы узнавать о новых сообщениях и объявлениях.',
      PushStatus.enabled =>
        'Это устройство зарегистрировано для получения уведомлений.',
      PushStatus.denied => 'Разрешение на уведомления не выдано. Его можно изменить в настройках устройства или браузера.',
      PushStatus.disabled => 'Push-уведомления на этом устройстве отключены.',
      PushStatus.error => 'Устройство пока не удалось зарегистрировать. Проверьте соединение и повторите попытку.',
    };
    return Scaffold(
      appBar: AppBar(title: const AppText('Уведомления')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Icon(
                status == PushStatus.enabled
                    ? LucideIcons.bellRing
                    : LucideIcons.bell,
                size: 52,
              ),
              const SizedBox(height: 24),
              AppText(
                text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 24),
              if (service.gateway.available && status != PushStatus.enabled)
                FilledButton(
                  onPressed: _busy ? null : () => _run(service.enable),
                  child: AppText(
                    _busy ? 'Подключение…' : 'Включить уведомления',
                  ),
                ),
              if (service.gateway.available &&
                  status != PushStatus.unconfigured &&
                  status != PushStatus.disabled) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _busy ? null : () => _run(service.disable),
                  child: const AppText('Отключить на этом устройстве'),
                ),
              ],
              const SizedBox(height: 24),
              const AppText(
                'На экране блокировки отображается только общее уведомление. Содержание сообщений доступно после входа в приложение.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
