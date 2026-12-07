import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/application/auth_controller.dart';
import '../features/push/push_service.dart';

final pushBindingProvider = Provider<void>((ref) {
  final service = ref.watch(pushServiceProvider);
  ref.listen(authControllerProvider, (_, next) {
    if (next.hasValue && !next.isLoading) {
      unawaited(service.bindUser(next.value?.id));
    }
  }, fireImmediately: true);
});
