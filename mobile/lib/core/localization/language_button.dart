import '../widgets/material_choice_sheet.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_locale.dart';

class LanguageButton extends ConsumerWidget {
  const LanguageButton({this.settingsTile = false, super.key});
  final bool settingsTile;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(appLocaleProvider).languageCode;
    Future<void> selectLanguage() async {
      final selected = await showMaterialChoiceSheet<String>(
        context: context,
        title: code == 'ru' ? 'Язык приложения' : 'Қолданба тілі',
        selected: code,
        choices: const {'ru': Text('Русский'), 'kk': Text('Қазақша')},
      );
      if (context.mounted && selected != null) {
        await ref.read(appLocaleProvider.notifier).select(selected);
      }
    }

    if (settingsTile) {
      return ListTile(
        leading: const Icon(LucideIcons.globe),
        title: Text(code == 'ru' ? 'Язык приложения' : 'Қолданба тілі'),
        subtitle: Text(code == 'ru' ? 'Русский' : 'Қазақша'),
        trailing: const Icon(LucideIcons.chevronRight, size: 16),
        onTap: selectLanguage,
      );
    }
    return TextButton(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      onPressed: selectLanguage,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.globe, size: 18),
          const SizedBox(width: 6),
          Text(
            code == 'ru' ? 'Русский' : 'Қазақша',
            style: const TextStyle(fontSize: 14),
          ),
        ],
      ),
    );
  }
}
