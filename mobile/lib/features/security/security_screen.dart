import 'package:m1917/core/widgets/lazy_record_list.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/localization/date_time_format.dart';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/material_select_field.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/application/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/domain/auth_user.dart';
import '../operations/work_screen.dart';
import '../operations/documents_screen.dart';
import '../../core/localization/language_button.dart';

void openSecurity(BuildContext context) =>
    Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const SecurityScreen()));

String securityError(Object error) {
  final code = error is DioException ? error.response?.data : null;
  final details = code is Map ? code['error'] : null;
  final name = details is Map ? details['code'] : null;
  return switch (name) {
    'incorrect_password' => 'Текущий пароль указан неверно.',
    'password_rate_limited' =>
      'Слишком много попыток. Повторите через 15 минут.',
    'password_unchanged' => 'Новый пароль должен отличаться от текущего.',
    _ => 'Не удалось выполнить действие. Проверьте соединение и повторите.',
  };
}

Future<bool> confirmSecurity(BuildContext context, String text) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Подтвердите действие'),
        content: AppText(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const AppText('Подтвердить'),
          ),
        ],
      ),
    ) ??
    false;

class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: AppColors.executiveHeader,
      appBar: AppBar(
        backgroundColor: AppColors.executiveHeader,
        foregroundColor: AppColors.onNavigation,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: AppText(
          'Профиль и безопасность',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: AppColors.onNavigation,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
        child: Material(
          color: colors.surface,
          child: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                  ),
                  children: [
                    Material(
                      color: colors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: ProfileSummary(user: user),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    ProfileMenuTile(
                      icon: LucideIcons.files,
                      title: 'Мои документы',
                      subtitle: 'Паспорт, медицинская книжка и другие файлы',
                      onTap: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const DocumentsPage(),
                        ),
                      ),
                    ),
                    if (user?.role == UserRole.admin)
                      ProfileMenuTile(
                        icon: LucideIcons.folderOpen,
                        title: 'Документы сотрудников',
                        subtitle:
                            'Загрузка и просмотр документов всех сотрудников',
                        onTap: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const DocumentsPage(admin: true),
                          ),
                        ),
                      ),
                    if (user?.role == UserRole.worker)
                      ProfileMenuTile(
                        icon: LucideIcons.userRoundCog,
                        title: 'Изменить профиль',
                        subtitle: 'Заявка и история решений администратора',
                        onTap: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ProfileRequestScreen(),
                          ),
                        ),
                      )
                    else
                      const ProfileInfoTile(),
                    ProfileMenuTile(
                      icon: LucideIcons.monitorSmartphone,
                      title: 'Активные сеансы',
                      subtitle: 'Проверьте устройства и завершите лишние входы',
                      onTap: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SessionsScreen(),
                        ),
                      ),
                    ),
                    ProfileMenuTile(
                      icon: LucideIcons.keyRound,
                      title: 'Сменить пароль',
                      subtitle: 'Остальные сеансы будут завершены',
                      onTap: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const PasswordScreen(),
                        ),
                      ),
                    ),
                    const ProfileLanguageTile(),
                    const SizedBox(height: AppSpacing.md),
                    ProfileMenuTile(
                      key: const Key('profile_logout'),
                      icon: LucideIcons.logOut,
                      title: 'Выйти',
                      destructive: true,
                      showChevron: false,
                      onTap: () =>
                          ref.read(authControllerProvider.notifier).logout(),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Center(
                      child: AppText(
                        'M1917 · v1.0.0',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ProfileSummary extends StatelessWidget {
  const ProfileSummary({required this.user, super.key});

  final AuthUser? user;

  String get roleLabel => switch (user?.role) {
    UserRole.worker => 'Работник',
    UserRole.master => 'Мастер',
    UserRole.admin => 'Администратор',
    UserRole.boss => 'Руководитель',
    null => '',
  };

  String get initials {
    final name = user?.fullName?.trim();
    if (name == null || name.isEmpty) return 'M';
    return name
        .split(RegExp(r'\s+'))
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: AppSpacing.xl,
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.onPrimaryContainer,
          child: Text(
            initials,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                user?.fullName ?? 'Мой аккаунт',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (roleLabel.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                AppText(
                  roleLabel,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (user?.phone.isNotEmpty == true) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Icon(
                      LucideIcons.phone,
                      size: AppSpacing.md,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(child: AppText(user!.phone)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class ProfileInfoTile extends StatelessWidget {
  const ProfileInfoTile({super.key});

  @override
  Widget build(BuildContext context) => ProfileMenuTile(
    icon: LucideIcons.userRoundCog,
    title: 'Изменение данных профиля',
    subtitle: 'Для изменения служебных данных обратитесь к администратору.',
    showChevron: false,
  );
}

class ProfileLanguageTile extends StatelessWidget {
  const ProfileLanguageTile({super.key});

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerLowest,
    borderRadius: BorderRadius.circular(AppRadius.md),
    clipBehavior: Clip.antiAlias,
    child: const LanguageButton(settingsTile: true),
  );
}

class ProfileMenuTile extends StatelessWidget {
  const ProfileMenuTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.destructive = false,
    this.showChevron = true,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool destructive;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = destructive ? colors.error : colors.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          key: Key('profile_action_${title.hashCode}'),
          minTileHeight: AppSpacing.xxl + AppSpacing.lg,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          leading: Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: destructive
                  ? colors.errorContainer
                  : colors.primaryContainer,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, color: color, size: AppSpacing.lg),
          ),
          title: AppText(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: destructive ? colors.error : colors.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: subtitle == null
              ? null
              : AppText(
                  subtitle!,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
          trailing: showChevron && onTap != null
              ? Icon(
                  LucideIcons.chevronRight,
                  size: AppSpacing.md,
                  color: colors.onSurfaceVariant,
                )
              : null,
          onTap: onTap,
        ),
      ),
    );
  }
}

class SessionsScreen extends ConsumerStatefulWidget {
  const SessionsScreen({super.key});
  @override
  ConsumerState<SessionsScreen> createState() => _SessionsState();
}

class _SessionsState extends ConsumerState<SessionsScreen> {
  bool busy = false;
  String? error;
  Future<void> revoke(Map<String, dynamic>? item) async {
    if (busy ||
        !await confirmSecurity(
          context,
          item == null
              ? 'Завершить все сеансы, кроме этого устройства?'
              : 'Завершить сеанс «${item['device_name']}»?',
        )) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (item?['current'] == true) {
        await ref.read(authControllerProvider.notifier).logout();
      } else {
        await ref
            .read(apiClientProvider)
            .dio
            .delete<void>(
              item == null
                  ? '/me/other-sessions'
                  : '/me/sessions/${item['id']}',
            );
        ref.invalidate(workDaysProvider('/me/sessions'));
      }
    } catch (e) {
      if (mounted) setState(() => error = securityError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String stamp(dynamic value) => formatDateTimeValue(value);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Активные сеансы')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ref
            .watch(workDaysProvider('/me/sessions'))
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: TextButton(
                  onPressed: () =>
                      ref.invalidate(workDaysProvider('/me/sessions')),
                  child: const AppText('Не удалось загрузить. Повторить'),
                ),
              ),
              data: (rows) => LazyRecordList(
                padding: const EdgeInsets.all(20),
                header: [
                  const AppText(
                    'Последняя активность отражает вход или обновление сеанса, а не каждое действие в приложении.',
                  ),
                  const SizedBox(height: 12),
                  if (error != null)
                    AppText(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (rows.isEmpty)
                    const ListTile(title: AppText('Активных сеансов нет')),
                ],
                footer: [
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: busy || rows.length < 2
                        ? null
                        : () => revoke(null),
                    child: const AppText('Завершить остальные сеансы'),
                  ),
                ],
                itemCount: rows.length,
                itemBuilder: (context, index) {
                  final row = rows[index];
                  return ListTile(
                    leading: const Icon(LucideIcons.monitorSmartphone),
                    title: AppText(
                      '${row['device_name']}${row['current'] == true ? ' · Это устройство' : ''}',
                    ),
                    subtitle: AppText(
                      'Вход: ${stamp(row['created_at'])}\nАктивность: ${stamp(row['last_used_at'])}',
                    ),
                    isThreeLine: true,
                    trailing: IconButton(
                      tooltip: tr(context, 'Завершить сеанс'),
                      onPressed: busy ? null : () => revoke(row),
                      icon: const Icon(LucideIcons.logOut),
                    ),
                  );
                },
              ),
            ),
      ),
    ),
  );
}

class PasswordScreen extends ConsumerStatefulWidget {
  const PasswordScreen({super.key});
  @override
  ConsumerState<PasswordScreen> createState() => _PasswordState();
}

class _PasswordState extends ConsumerState<PasswordScreen> {
  final form = GlobalKey<FormState>();
  final current = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    current.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .post<void>(
            '/me/password',
            data: {
              'current_password': current.text,
              'new_password': password.text,
            },
          );
      ref.invalidate(workDaysProvider('/me/sessions'));
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: AppText('Пароль изменён. Остальные сеансы завершены.'),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => error = securityError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Смена пароля')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const AppText(
                'После смены пароля остальные устройства потеряют доступ. На этом устройстве вход сохранится.',
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: current,
                enabled: !busy,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(labelText: 'Текущий пароль')
                    .localized(context),
                validator: localizedValidator(
                  context,
                  (v) =>
                      v == null || v.isEmpty ? 'Введите текущий пароль' : null,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: password,
                enabled: !busy,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(labelText: 'Новый пароль')
                    .localized(context),
                validator: localizedValidator(
                  context,
                  (v) => v == null || v.length < 8 || v.length > 128
                      ? 'От 8 до 128 символов'
                      : v == current.text
                      ? 'Выберите другой пароль'
                      : null,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: confirmation,
                enabled: !busy,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(labelText: 'Повторите новый пароль')
                    .localized(context),
                validator: localizedValidator(
                  context,
                  (v) => v != password.text ? 'Пароли не совпадают' : null,
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: AppText(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: busy ? null : submit,
                child: AppText(busy ? 'Сохранение…' : 'Сменить пароль'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class ProfileRequestScreen extends ConsumerStatefulWidget {
  const ProfileRequestScreen({super.key});
  @override
  ConsumerState<ProfileRequestScreen> createState() => _ProfileRequestState();
}

class _ProfileRequestState extends ConsumerState<ProfileRequestScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final reason = TextEditingController();
  String original = '';
  bool busy = false;
  String? error;
  String? city;
  @override
  void initState() {
    super.initState();
    original = ref.read(authControllerProvider).value?.fullName ?? '';
    name.text = original;
  }

  @override
  void dispose() {
    name.dispose();
    reason.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    if (name.text.trim() == original && city == null) {
      setState(() => error = 'Измените имя или выберите новый город.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .post<void>(
            '/workers/me/change-request',
            data: {
              if (name.text.trim() != original) 'full_name': name.text.trim(),
              if (city != null) 'city_id': city,
              if (reason.text.trim().isNotEmpty) 'reason': reason.text.trim(),
            },
          );
      if (!mounted) return;
      ref.invalidate(workDaysProvider('/workers/me/change-requests'));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: AppText(
            'Заявка отправлена администратору. Профиль пока не изменён.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => error = securityError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Изменение профиля')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const AppText(
                'Изменения вступят в силу после одобрения. Телефон, роль, табельный номер и назначения меняет только администратор. Для исправления паспортных данных обратитесь к нему лично.',
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: name,
                enabled: !busy,
                decoration: InputDecoration(labelText: 'ФИО')
                    .localized(context),
                maxLength: 255,
                validator: localizedValidator(
                  context,
                  (v) => v == null || v.trim().isEmpty ? 'Введите ФИО' : null,
                ),
              ),
              const SizedBox(height: 12),
              ref
                  .watch(workDaysProvider('/cities'))
                  .when(
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => TextButton(
                      onPressed: () =>
                          ref.invalidate(workDaysProvider('/cities')),
                      child: const AppText('Повторить загрузку городов'),
                    ),
                    data: (cities) => MaterialSelectField<String>(
                      initialValue: city,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Новый город (необязательно)',
                      ).localized(context),
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: AppText('Без изменений'),
                        ),
                        for (final c in cities)
                          DropdownMenuItem(
                            value: c['id'] as String,
                            child: AppText(c['name'] as String),
                          ),
                      ],
                      onChanged: busy
                          ? null
                          : (value) => setState(() => city = value),
                    ),
                  ),
              const SizedBox(height: 16),
              TextFormField(
                controller: reason,
                enabled: !busy,
                decoration: InputDecoration(labelText: 'Причина изменения')
                    .localized(context),
                maxLength: 1000,
                maxLines: 3,
              ),
              if (error != null)
                AppText(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              FilledButton(
                onPressed: busy ? null : submit,
                child: AppText(busy ? 'Отправка…' : 'Отправить заявку'),
              ),
              const SizedBox(height: 32),
              AppText(
                'Мои заявки',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              ref
                  .watch(workDaysProvider('/workers/me/change-requests'))
                  .when(
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => TextButton(
                      onPressed: () => ref.invalidate(
                        workDaysProvider('/workers/me/change-requests'),
                      ),
                      child: const AppText('Повторить загрузку заявок'),
                    ),
                    data: (rows) => Column(
                      children: [
                        if (rows.isEmpty)
                          const ListTile(title: AppText('Заявок пока нет')),
                        for (final row in rows)
                          ListTile(
                            title: AppText(switch (row['status']) {
                              'APPROVED' => 'Одобрена',
                              'REJECTED' => 'Отклонена',
                              _ => 'На рассмотрении',
                            }),
                            subtitle: AppText(
                              '${formatDateTimeValue(row['created_at'])}\n${row['changes']}\n${row['review_note'] ?? 'Комментарий администратора пока отсутствует'}',
                            ),
                          ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    ),
  );
}

class RecoveryHelpScreen extends StatelessWidget {
  const RecoveryHelpScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Восстановление доступа')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(LucideIcons.keyRound, size: 48),
            const SizedBox(height: 24),
            AppText(
              'Поможет администратор',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            const AppText(
              'Автоматическое восстановление по SMS ещё не подключено.\n\nОбратитесь к администратору вашей организации по известному вам рабочему контакту. Сообщите ФИО и табельный номер. После проверки личности администратор задаст временный пароль и завершит прежние сеансы.\n\nПосле входа смените временный пароль в разделе «Профиль и безопасность». Никому не сообщайте свой действующий пароль.',
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const AppText('Вернуться ко входу'),
            ),
          ],
        ),
      ),
    ),
  );
}
