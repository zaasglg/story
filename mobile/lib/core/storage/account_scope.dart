import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Account-bound caches must never survive an authentication transition.
final accountScopeProvider = NotifierProvider<AccountScope, int>(
  AccountScope.new,
);

class AccountScope extends Notifier<int> {
  @override
  int build() => 0;

  void reset() => state++;
}
