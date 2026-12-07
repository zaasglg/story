import '../../../core/widgets/material_choice_sheet.dart';
import '../../../core/localization/localized_widgets.dart';
import '../../../core/localization/translations.dart';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/design_tokens.dart';
import '../../../app/theme.dart';
import '../../../core/views/widgets/app_brand.dart';
import '../../security/security_screen.dart';
import '../application/auth_controller.dart';
import 'phone_input_formatter.dart';
import '../../../core/localization/language_button.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController(text: '+7');
  final _passwordController = TextEditingController();
  bool _submitting = false;
  bool _hidePassword = true;
  String _country = 'KZ';

  Future<void> _callRecruitment() async {
    try {
      final opened = await launchUrl(
        Uri(scheme: 'tel', path: '+77718872002'),
        mode: LaunchMode.externalApplication,
      );
      if (opened) return;
    } catch (_) {
      // Show the contact number when this device cannot open a dialer.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: AppText(
          'Не удалось открыть звонок. Позвоните: +7 771 887 2002',
        ),
      ),
    );
  }

  Future<void> _pickCountry() async {
    final country = await showMaterialChoiceSheet<String>(
      context: context,
      title: tr(context, 'Елді таңдау'),
      selected: _country,
      choices: const {
        'KZ': AppText('🇰🇿 Қазақстан (+7)'),
        'RU': AppText('🇷🇺 Ресей (+7)'),
      },
    );
    if (mounted && country != null) setState(() => _country = country);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _phoneValidator(String? value) {
    if (value == null ||
        !RegExp(r'^\+7\d{10}$')
            .hasMatch(PhoneInputFormatter.normalized(value))) {
      return 'Телефонды халықаралық форматта енгізіңіз';
    }
    return null;
  }

  String? _passwordValidator(String? value) {
    if (value == null || value.isEmpty) return 'Құпиясөзді енгізіңіз';
    return null;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .login(
            phone: PhoneInputFormatter.normalized(_phoneController.text),
            password: _passwordController.text,
          );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppText(
              error is DioException
                  ? 'Кіру мүмкін болмады. Деректер мен байланысты тексеріңіз.'
                  : 'Сессияны сақтау мүмкін болмады. Браузер баптауларын тексеріңіз.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= AppSizes.authDesktopBreakpoint;
            final form = _LoginForm(
              formKey: _formKey,
              phoneController: _phoneController,
              passwordController: _passwordController,
              submitting: _submitting,
              hidePassword: _hidePassword,
              country: _country,
              onCountry: _pickCountry,
              onVisibility: () =>
                  setState(() => _hidePassword = !_hidePassword),
              onSubmit: _submit,
              phoneValidator: _phoneValidator,
              passwordValidator: _passwordValidator,
              onRecruitment: _callRecruitment,
            );
            return SingleChildScrollView(
              padding: EdgeInsets.all(wide ? AppSpacing.xxl : AppSpacing.md),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      (constraints.maxHeight -
                              (wide ? AppSpacing.xxl * 2 : AppSpacing.xxl))
                          .clamp(0, double.infinity),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSizes.authContentWidth,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Row(
                          children: [
                            Expanded(child: AppBrand()),
                            LanguageButton(),
                          ],
                        ),
                        SizedBox(height: wide ? AppSpacing.xxl : AppSpacing.md),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Expanded(child: _WorkspaceIntroduction()),
                              const SizedBox(width: AppSpacing.xxl * 2),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: AppSizes.loginWidth,
                                ),
                                child: _LoginPanel(child: form),
                              ),
                            ],
                          )
                        else
                          Align(
                            alignment: Alignment.center,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: AppSizes.loginWidth,
                              ),
                              child: _LoginPanel(child: form),
                            ),
                          ),
                        SizedBox(
                          height: wide ? AppSpacing.xxl * 2 : AppSpacing.xl,
                        ),
                        const Divider(),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: AppText(
                                'Тек ұйым қызметкерлеріне арналған',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Text(
                              'Atlas Holding',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LoginForm extends StatelessWidget {
  const _LoginForm({
    required this.formKey,
    required this.phoneController,
    required this.passwordController,
    required this.submitting,
    required this.hidePassword,
    required this.country,
    required this.onCountry,
    required this.onVisibility,
    required this.onSubmit,
    required this.phoneValidator,
    required this.passwordValidator,
    required this.onRecruitment,
  });
  final GlobalKey<FormState> formKey;
  final TextEditingController phoneController;
  final TextEditingController passwordController;
  final bool submitting;
  final bool hidePassword;
  final String country;
  final VoidCallback onCountry;
  final VoidCallback onVisibility;
  final VoidCallback onSubmit;
  final FormFieldValidator<String> phoneValidator;
  final FormFieldValidator<String> passwordValidator;
  final VoidCallback onRecruitment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AutofillGroup(
      child: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(
              'Рабочее пространство',
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              header: true,
              child: AppText(
                'Жүйеге кіру',
                style: theme.textTheme.headlineLarge,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppText(
              'Жұмыс кеңістігіне кіру үшін\nтелефон нөмірі мен құпиясөзді енгізіңіз.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppText('Телефон нөмірі', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              label: tr(context, 'Телефон нөмірі'),
              child: TextFormField(
                key: const Key('login_phone'),
                controller: phoneController,
                enabled: !submitting,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                inputFormatters: const [PhoneInputFormatter()],
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: InputDecoration(
                  hintText: '+7 (700) 000-00-00',
                  prefixIcon: TextButton(
                    key: const Key('login_country'),
                    onPressed: submitting ? null : onCountry,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(country),
                        const Icon(Icons.keyboard_arrow_down_rounded),
                      ],
                    ),
                  ),
                ).localized(context),
                validator: localizedValidator(context, phoneValidator),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppText('Құпиясөз', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              label: tr(context, 'Құпиясөз'),
              child: TextFormField(
                key: const Key('login_password'),
                controller: passwordController,
                enabled: !submitting,
                obscureText: hidePassword,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) {
                  if (!submitting) onSubmit();
                },
                decoration: InputDecoration(
                  suffixIcon: IconButton(
                    key: const Key('login_password_visibility'),
                    tooltip: tr(
                      context,
                      hidePassword ? 'Құпиясөзді көрсету' : 'Құпиясөзді жасыру',
                    ),
                    onPressed: submitting ? null : onVisibility,
                    icon: Icon(
                      hidePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ).localized(context),
                validator: localizedValidator(context, passwordValidator),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('login_recovery'),
                onPressed: submitting
                    ? null
                    : () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RecoveryHelpScreen(),
                        ),
                      ),
                child: const AppText('Құпиясөзді ұмыттыңыз ба?'),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              key: const Key('login_submit'),
              onPressed: submitting ? null : onSubmit,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(child: AppText(submitting ? 'Кіруде…' : 'Кіру')),
                  const SizedBox(width: AppSpacing.md),
                  const Icon(Icons.arrow_forward_rounded),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            _RecruitmentContact(onTap: onRecruitment),
          ],
        ),
      ),
    );
  }
}

class _RecruitmentContact extends StatelessWidget {
  const _RecruitmentContact({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: AppColors.finance,
      borderRadius: BorderRadius.circular(AppRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('recruitment_call'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(
                Icons.phone_in_talk_outlined,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      'Хотите устроиться на работу?',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text('+7 700 331 1234', style: theme.textTheme.titleSmall),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const Icon(Icons.north_east_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkspaceIntroduction extends StatelessWidget {
  const _WorkspaceIntroduction();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.operations,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            'Команда.\nОбъекты.\nРезультат.',
            style: theme.textTheme.displayMedium?.copyWith(
              fontSize: AppSizes.authDisplay,
              fontWeight: FontWeight.w600,
              height: 1.13,
              letterSpacing: -2,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const SizedBox(
            width: AppSizes.profileAvatar,
            child: Divider(thickness: 2),
          ),
          const SizedBox(height: AppSpacing.lg),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.loginWidth),
            child: AppText(
              'Ваша смена, команда и рабочие задачи — в одном пространстве.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          const Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: [
              _WorkspaceTopic(
                icon: Icons.calendar_today_outlined,
                text: 'Смены',
              ),
              _WorkspaceTopic(icon: Icons.people_outline, text: 'Команда'),
              _WorkspaceTopic(icon: Icons.domain_outlined, text: 'Объекты'),
            ],
          ),
        ],
      ),
    );
  }
}

class _WorkspaceTopic extends StatelessWidget {
  const _WorkspaceTopic({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: AppSpacing.sm),
      AppText(text, style: Theme.of(context).textTheme.labelLarge),
    ],
  );
}

class _LoginPanel extends StatelessWidget {
  const _LoginPanel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadius.xl),
    ),
    child: Theme(
      data: Theme.of(context).copyWith(
        inputDecorationTheme: Theme.of(context).inputDecorationTheme
            .copyWith(fillColor: Theme.of(context).colorScheme.surface),
      ),
      child: child,
    ),
  );
}
