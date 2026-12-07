import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../operations/communications_screen.dart';
import 'push_settings_screen.dart';

class NotificationInboxScreen extends StatelessWidget {
  const NotificationInboxScreen({this.onOpenApprovals, super.key});
  final VoidCallback? onOpenApprovals;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const AppText('Уведомления'),
      actions: [
        IconButton(
          tooltip: tr(context, 'Настройки уведомлений'),
          icon: const Icon(LucideIcons.settings),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const PushSettingsScreen()),
          ),
        ),
      ],
    ),
    body: Column(
      children: [
        if (onOpenApprovals != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                onOpenApprovals!();
              },
              icon: const Icon(LucideIcons.listChecks),
              label: const AppText('Открыть согласования'),
            ),
          ),
        const Expanded(child: CommunicationsScreen(notifications: true)),
      ],
    ),
  );
}
