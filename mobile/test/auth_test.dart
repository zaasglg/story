import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/app/app.dart';
import 'package:m1917/app/router.dart';
import 'package:m1917/core/localization/app_locale.dart';

import 'package:m1917/features/auth/data/auth_repository.dart';
import 'package:m1917/features/auth/domain/auth_user.dart';
import 'package:m1917/features/workforce/data/workforce_repository.dart';
import 'package:m1917/features/workforce/domain/worker_summary.dart';
import 'package:m1917/features/home/worker_dashboard.dart';

class KazakhTestLocale extends AppLocaleController {
  @override
  Locale build() => const Locale('kk');
  @override
  Future<void> bindUser(String? userId) async {}
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository([this.user]);

  AuthUser? user;
  String? submittedPhone;
  String? submittedPassword;

  @override
  Future<void> logout() async => user = null;

  @override
  Future<AuthUser?> restoreSession() async => user;

  @override
  Future<AuthUser> login({
    required String phone,
    required String password,
    required String deviceName,
  }) async {
    submittedPhone = phone;
    submittedPassword = password;
    return user ??
        const AuthUser(
          id: "worker-id",
          phone: "+77071234567",
          role: UserRole.worker,
          status: "ACTIVE",
        );
  }
}

class PendingLoginRepository extends FakeAuthRepository {
  final result = Completer<AuthUser>();
  @override
  Future<AuthUser> login({
    required String phone,
    required String password,
    required String deviceName,
  }) => result.future;
}

class RetrySessionRepository extends FakeAuthRepository {
  bool offline = true;
  @override
  Future<AuthUser?> restoreSession() async {
    if (offline) throw StateError('Temporary connection failure');
    return null;
  }
}

class OfflineSessionRepository extends FakeAuthRepository {
  bool offline = true;
  int attempts = 0;
  @override
  Future<AuthUser?> restoreSession() async {
    attempts++;
    if (offline) {
      throw DioException(
        requestOptions: RequestOptions(path: '/me'),
        type: DioExceptionType.connectionError,
      );
    }
    return null;
  }
}

void main() {
  testWidgets(
    'pending login keeps form and failed login retains entered data',
    (tester) async {
      final repository = PendingLoginRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appLocaleProvider.overrideWith(KazakhTestLocale.new),
            authRepositoryProvider.overrideWithValue(repository),
          ],
          child: const M1917App(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), '+77071234567');
      await tester.enterText(find.byType(TextFormField).at(1), 'test-password');
      await tester.tap(find.text('Кіру'));
      await tester.pumpAndSettle();
      expect(find.text('Кіруде…'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(2));
      repository.result.completeError(
        DioException(
          requestOptions: RequestOptions(path: '/auth/login'),
          type: DioExceptionType.connectionTimeout,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Кіру'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).at(0))
            .controller!
            .text,
        '+7 (707) 123-45-67',
      );
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).at(1))
            .controller!
            .text,
        'test-password',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('startup connection error offers retry instead of signing out', (
    tester,
  ) async {
    final repository = RetrySessionRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLocaleProvider.overrideWith(KazakhTestLocale.new),
          authRepositoryProvider.overrideWithValue(repository),
          workerDashboardProvider.overrideWith(
            (ref) async => {
              'server_time': '2026-10-30T08:00:00+03:00',
              'utc_offset_minutes': 180,
              'work_date': '2026-10-30',
              'state': 'NONE',
              'hours': '0',
              'm3': '0',
            },
          ),
        ],
        child: const M1917App(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Қайталау'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    repository.offline = false;
    await tester.tap(find.text('Қайталау'));
    await tester.pumpAndSettle();
    expect(find.text('Кіру'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('session check recovers automatically when the server returns', (
    tester,
  ) async {
    final repository = OfflineSessionRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: const M1917App(),
      ),
    );
    await tester.pumpAndSettle();
    expect(repository.attempts, 1);
    expect(find.byType(TextFormField), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(repository.attempts, 2);
    repository.offline = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(repository.attempts, 3);
    expect(find.byType(TextFormField), findsNWidgets(2));
    await tester.pump(const Duration(seconds: 10));
    expect(repository.attempts, 3);
  });

  testWidgets('session retry timer is cancelled when the app is disposed', (
    tester,
  ) async {
    final repository = OfflineSessionRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: const M1917App(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
    expect(repository.attempts, 1);
    expect(tester.takeException(), isNull);
  });

  test('roles have fixed destinations', () {
    expect(destinationForRole(UserRole.worker), '/worker');
    expect(destinationForRole(UserRole.master), '/master');
    expect(destinationForRole(UserRole.admin), '/web-panel');
    expect(destinationForRole(UserRole.boss), '/web-panel');
  });

  testWidgets('login never asks the user to select a role', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLocaleProvider.overrideWith(KazakhTestLocale.new),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        ],
        child: const M1917App(),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics && widget.properties.label == 'Телефон нөмірі',
      ),
      findsOneWidget,
    );
    expect(find.text('Кіру'), findsOneWidget);
    expect(find.text('Құпиясөз'), findsOneWidget);
    expect(find.text('SMS код'), findsNothing);
    expect(find.text('Рөл'), findsNothing);
    expect(find.byType(DropdownButton<UserRole>), findsNothing);
  });

  testWidgets('login submits phone and untrimmed password directly', (
    tester,
  ) async {
    final repository = FakeAuthRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLocaleProvider.overrideWith(KazakhTestLocale.new),
          authRepositoryProvider.overrideWithValue(repository),
          ownProfileProvider.overrideWith(
            (ref) async => const WorkerSummary(
              id: 'worker-id',
              fullName: 'Worker',
              city: null,
              brigadeName: null,
            ),
          ),
          publicWorkersProvider.overrideWith((ref) async => const []),
        ],
        child: const M1917App(),
      ),
    );
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '+77071234567');
    expect(
      tester.widget<TextFormField>(fields.at(0)).controller!.text,
      '+7 (707) 123-45-67',
    );
    await tester.enterText(fields.at(1), ' password-with-spaces ');
    await tester.tap(find.text('Кіру'));
    await tester.pumpAndSettle();
    expect(repository.submittedPhone, '+77071234567');
    expect(repository.submittedPassword, ' password-with-spaces ');
    expect(find.text('Басты бет'), findsNWidgets(2));
    expect(find.text('Профиль'), findsOneWidget);
  });

  testWidgets('compact login validates and toggles password visibility', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakeAuthRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLocaleProvider.overrideWith(KazakhTestLocale.new),
          authRepositoryProvider.overrideWithValue(repository),
        ],
        child: const M1917App(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('KZ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🇷🇺 Ресей (+7)'));
    await tester.pumpAndSettle();
    expect(find.text('RU'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final password = find.byType(TextField).at(1);
    expect(tester.widget<TextField>(password).obscureText, isTrue);
    await tester.tap(find.byTooltip('Құпиясөзді көрсету'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(password).obscureText, isFalse);
    await tester.ensureVisible(find.text('Кіру'));
    await tester.tap(find.text('Кіру'));
    await tester.pumpAndSettle();
    expect(
      find.text('Телефонды халықаралық форматта енгізіңіз'),
      findsOneWidget,
    );
    expect(find.text('Құпиясөзді енгізіңіз'), findsOneWidget);
    expect(repository.submittedPhone, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login scrolls with enlarged text and an open keyboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLocaleProvider.overrideWith(KazakhTestLocale.new),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        ],
        child: const M1917App(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const Key('login_submit')));
    await tester.tap(find.byKey(const Key('login_submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('Телефонды халықаралық форматта енгізіңіз'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.byKey(const Key('recruitment_call')));
    expect(
      find.byKey(const Key('recruitment_call')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('worker session routes only to worker shell', (tester) async {
    const worker = AuthUser(
      id: 'worker-id',
      phone: '+77071234567',
      role: UserRole.worker,
      status: 'ACTIVE',
      fullName: 'Оразғали Асан',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLocaleProvider.overrideWith(KazakhTestLocale.new),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(worker)),
          workerDashboardProvider.overrideWith(
            (ref) async => {
              'server_time': '2026-10-30T08:00:00+03:00',
              'utc_offset_minutes': 180,
              'work_date': '2026-10-30',
              'state': 'NONE',
              'hours': '0',
              'm3': '0',
            },
          ),
          ownProfileProvider.overrideWith(
            (ref) async => const WorkerSummary(
              id: 'worker-id',
              fullName: 'Оразғали Асан',
              city: 'Lipetsk',
              brigadeName: null,
            ),
          ),
          publicWorkersProvider.overrideWith((ref) async => const []),
        ],
        child: const M1917App(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Оразғали Асан'), findsOneWidget);
    expect(find.text('Басты бет'), findsNWidgets(2));
    expect(find.text('Профиль'), findsOneWidget);
    expect(find.text('Менің бригадам'), findsNothing);
  });
}
