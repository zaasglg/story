import '../core/localization/localized_widgets.dart';
import '../core/localization/translations.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/localization/app_locale.dart';

import 'router.dart';
import 'theme.dart';
import 'navigation_keys.dart';
import 'push_binding.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/operations/communications_screen.dart';
import '../features/operations/work_screen.dart';
import '../features/push/push_service.dart';

class M1917App extends ConsumerWidget {
  const M1917App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(authControllerProvider, (previous, next) {
      if (!next.hasValue) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          ref.read(appLocaleProvider.notifier).bindUser(next.value?.id);
        }
      });
    });
    ref.watch(pushBindingProvider);
    ref.listen(pushEventsProvider, (_, next) {
      final event = next.asData?.value;
      if (event == null || ref.read(authControllerProvider).value == null) {
        return;
      }
      ref.invalidate(workDaysProvider('/me/notifications'));
      void inbox() {
        if (ref.read(authControllerProvider).value == null) return;
        rootNavigatorKey.currentState?.push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const AppText('Уведомления')),
              body: const CommunicationsScreen(notifications: true),
            ),
          ),
        );
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (event.opened) {
          inbox();
        } else {
          appMessengerKey.currentState?.showSnackBar(
            SnackBar(
              content: const AppText('Новое уведомление Atlas Holding'),
              action: SnackBarAction(
                label: tr(context, 'Открыть'),
                onPressed: inbox,
              ),
            ),
          );
        }
      });
    });
    return MaterialApp.router(
      scaffoldMessengerKey: appMessengerKey,
      title: 'Atlas Holding',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      builder: (context, child) {
        // go_router and native plugins still contain legacy Material widgets.
        // ignore: deprecated_member_use
        return MaterialUiCompatibilityBridge(
          child: child ?? const SizedBox.shrink(),
        );
      },
      locale: ref.watch(appLocaleProvider),
      supportedLocales: const [Locale('ru'), Locale('kk')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
