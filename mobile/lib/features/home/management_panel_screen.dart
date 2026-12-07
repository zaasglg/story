import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';

import 'boss_home_overview.dart';
import 'administrators_screen.dart';
import 'public_directory_screen.dart';
import 'support_queue_screen.dart';
import '../operations/communications_screen.dart';
import 'audit_screen.dart';
import 'boss_objects_screen.dart';
import 'boss_equipment_screen.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/design_tokens.dart';
import '../../core/views/widgets/app_brand.dart';
import '../auth/application/auth_controller.dart';
import '../auth/domain/auth_user.dart';
import 'admin_resource_screen.dart';
import 'admin_payroll_screen.dart';
import 'admin_expenses_screen.dart';
import '../operations/documents_screen.dart';
import 'boss_notes_screen.dart';
import 'admin_resources.dart';
import 'admin_home_overview.dart';
import 'management_repository.dart';
import 'boss_finance_screen.dart';
import 'boss_resources.dart';
import 'workers_directory_screen.dart';
import '../operations/attendance_day_screen.dart';
import '../push/notification_inbox_screen.dart';
import '../security/security_screen.dart';
import '../news/presentation/news_feed_screen.dart';

class ManagementPanelScreen extends ConsumerStatefulWidget {
  const ManagementPanelScreen({required this.role, super.key});

  final UserRole role;

  @override
  ConsumerState<ManagementPanelScreen> createState() =>
      _ManagementPanelScreenState();
}

class _ManagementPanelScreenState extends ConsumerState<ManagementPanelScreen> {
  int _selected = 0;

  bool get _isBoss => widget.role == UserRole.boss;

  List<int> get _primarySections => [
    0,
    for (final path
        in _isBoss
            ? const ['/boss/workers', '/boss/finance', '/chats']
            : const [
                '/admin/workers',
                '/admin/attendance',
                '/admin/objects',
                '/chats',
              ])
      _sections.indexWhere((section) => section.path == path),
  ];

  final _scaffoldKey = GlobalKey<ScaffoldState>();

  void _showSections() => _scaffoldKey.currentState?.openDrawer();

  List<_PanelSection> get _sections => _isBoss
      ? const [
          _PanelSection('Шолу', LucideIcons.layoutGrid),
          _PanelSection('Новости', LucideIcons.newspaper, '/news'),
          _PanelSection('Қызметкерлер', LucideIcons.users, '/boss/workers'),
          _PanelSection('Объектілер', LucideIcons.building2, '/boss/objects'),
          _PanelSection('Қаржы', LucideIcons.wallet, '/boss/finance'),
          _PanelSection('Начисления', LucideIcons.banknote, '/boss/ledger'),
          _PanelSection('Заметки', LucideIcons.notebookPen, '/boss/notes'),
          _PanelSection(
            'Келісімдер',
            LucideIcons.listChecks,
            '/boss/pending-approvals',
          ),
          _PanelSection('Жабдық', LucideIcons.wrench, '/boss/equipment'),
          _PanelSection(
            'Банковские счета компании',
            LucideIcons.landmark,
            '/boss/bank-accounts',
          ),
          _PanelSection(
            'Личные банковские счета',
            LucideIcons.lockKeyhole,
            '/boss/personal-bank-accounts',
          ),
          _PanelSection(
            'Контакты организации',
            LucideIcons.contact,
            '/organization/contacts',
          ),
          _PanelSection('Чат', LucideIcons.messagesSquare, '/chats'),
          _PanelSection(
            'Действия администратора',
            LucideIcons.history,
            '/boss/audit',
          ),
          _PanelSection(
            'Администраторы',
            LucideIcons.userRoundCog,
            '/boss/administrators',
          ),
        ]
      : const [
          _PanelSection('Шолу', LucideIcons.layoutGrid),
          _PanelSection('Новости', LucideIcons.newspaper, '/news'),
          _PanelSection('Қызметкерлер', LucideIcons.users, '/admin/workers'),
          _PanelSection('Объектілер', LucideIcons.building2, '/admin/objects'),
          _PanelSection('Города', LucideIcons.mapPin, '/admin/cities'),
          _PanelSection('Кесте', LucideIcons.calendarDays, '/admin/schedules'),
          _PanelSection('Табель', LucideIcons.clock, '/admin/attendance'),
          _PanelSection('Бригады', LucideIcons.users, '/admin/brigades'),
          _PanelSection('Тарифы', LucideIcons.tag, '/admin/tariffs'),
          _PanelSection('Документы', LucideIcons.files, '/admin/documents'),
          _PanelSection('Расходы', LucideIcons.receipt, '/admin/expenses'),
          _PanelSection(
            'Расчёт зарплаты',
            LucideIcons.wallet,
            '/admin/payroll',
          ),
          _PanelSection(
            'Выплаты',
            LucideIcons.banknote,
            '/admin/financial-requests',
          ),
          _PanelSection(
            'Изменения профиля',
            LucideIcons.userRoundCog,
            '/admin/change-requests',
          ),
          _PanelSection(
            'Разрешения',
            LucideIcons.badgeCheck,
            '/admin/work-authorizations',
          ),
          _PanelSection(
            'Контакты организации',
            LucideIcons.contact,
            '/organization/contacts',
          ),
          _PanelSection('Чат', LucideIcons.messagesSquare, '/chats'),
          _PanelSection(
            'Действия администратора',
            LucideIcons.history,
            '/admin/audit',
          ),
          _PanelSection('Жабдық', LucideIcons.wrench, '/admin/equipment'),
          _PanelSection(
            'Календарь объектов',
            LucideIcons.calendar,
            '/admin/object-calendar',
          ),
          _PanelSection(
            'Қолдау',
            LucideIcons.headset,
            '/admin/support-tickets',
          ),
          _PanelSection(
            'Посещаемость',
            LucideIcons.clock,
            '/admin/attendance-summary',
          ),
        ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final section = _sections[_selected];
    final navyHeader =
        _selected == 0 ||
        const {
          '/admin/workers',
          '/admin/cities',
          '/admin/schedules',
          '/admin/attendance',
          '/admin/attendance-summary',
          '/admin/financial-requests',
          '/admin/work-authorizations',
          '/admin/object-calendar',
          '/admin/payroll',
          '/admin/expenses',
          '/admin/documents',
          '/boss/finance',
          '/boss/objects',
          '/boss/bank-accounts',
          '/boss/workers',
        }.contains(section.path);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: navyHeader
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        key: _scaffoldKey,
        extendBody: !wide,
        drawer: wide
            ? null
            : _ManagementDrawer(
                sections: _sections,
                selected: _selected,
                isBoss: _isBoss,
                onClose: () => _scaffoldKey.currentState?.closeDrawer(),
                onSelected: (index) {
                  _scaffoldKey.currentState?.closeDrawer();
                  setState(() => _selected = index);
                },
              ),
        backgroundColor: Colors.transparent,
        bottomNavigationBar: wide
            ? null
            : PanelBottomBar(
                selectedIndex: _primarySections.contains(_selected)
                    ? _primarySections.indexOf(_selected)
                    : 0,
                onSelected: (index) {
                  setState(() => _selected = _primarySections[index]);
                },
                destinations: [
                  for (final index in _primarySections)
                    NavigationDestination(
                      icon: Icon(_sections[index].icon),
                      label: tr(context, _sections[index].label),
                    ),
                ],
              ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            color: navyHeader ? AppColors.executiveHeader : AppColors.surface,
          ),
          child: SafeArea(
            child: Row(
              children: [
                if (wide)
                  Container(
                    width: 248,
                    decoration: BoxDecoration(
                      color: AppColors.navigation,
                      border: Border(
                        right: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                    child: _NavigationContent(
                      sections: _sections,
                      selected: _selected,
                      roleLabel: _isBoss
                          ? 'Басшылық панелі'
                          : 'Әкімшілік панель',
                      onSelected: (index) => setState(() => _selected = index),
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      wide ? AppSpacing.md : 0,
                      0,
                      wide ? AppSpacing.md : 0,
                      0,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.zero,
                      child: Material(
                        color: AppColors.surface,
                        child: Column(
                          children: [
                            if (_selected == 0)
                              BossHomeHeader(
                                onOpenMenu: wide ? null : _showSections,
                                roleLabel: _isBoss
                                    ? 'Руководитель'
                                    : 'Администратор',
                                onOpenApprovals: () => setState(
                                  () => _selected = _sections.indexWhere(
                                    (section) =>
                                        section.path ==
                                        (_isBoss
                                            ? '/boss/pending-approvals'
                                            : '/admin/financial-requests'),
                                  ),
                                ),
                              )
                            else
                              PanelHeader(
                                dark: navyHeader,
                                onOpenMenu: wide ? null : _showSections,
                                title: !_isBoss && _selected == 0
                                    ? 'Atlas Holding'
                                    : section.path ==
                                          '/admin/work-authorizations'
                                    ? 'Разрешения на работу'
                                    : section.path == '/boss/audit' ||
                                          section.path == '/admin/audit'
                                    ? 'Журнал действий'
                                    : section.path == '/boss/finance'
                                    ? 'Финансы'
                                    : section.path == '/boss/bank-accounts'
                                    ? 'Счета компании'
                                    : section.path == '/admin/attendance' ||
                                          section.path ==
                                              '/admin/attendance-summary'
                                    ? 'Посещаемость'
                                    : section.label,
                                roleLabel: _isBoss
                                    ? 'Руководитель'
                                    : 'Администратор',
                                compact: !wide,
                                onOpenApprovals: _isBoss
                                    ? () {
                                        if (!mounted) return;
                                        setState(
                                          () =>
                                              _selected = _sections.indexWhere(
                                                (item) =>
                                                    item.path ==
                                                    '/boss/pending-approvals',
                                              ),
                                        );
                                      }
                                    : null,
                                onLogout: () => ref
                                    .read(authControllerProvider.notifier)
                                    .logout(),
                              ),
                            Expanded(child: _sectionBody(section)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionBody(_PanelSection section) => section.path == null
      ? _Overview(
          isBoss: _isBoss,
          sections: _sections,
          onSelected: (index) => setState(() => _selected = index),
        )
      : !_isBoss && section.path == '/admin/support-tickets'
      ? const SupportQueueScreen()
      : section.path == '/news'
      ? NewsFeedScreen(role: widget.role)
      : section.path == '/organization/contacts'
      ? PublicDirectoryScreen(contacts: true, manage: !_isBoss)
      : section.path == '/chats'
      ? const CommunicationsScreen(notifications: false)
      : section.path == '/boss/audit' || section.path == '/admin/audit'
      ? AuditScreen(boss: _isBoss)
      : _isBoss && section.path == '/boss/administrators'
      ? const AdministratorsScreen()
      : _isBoss && section.path == '/boss/objects'
      ? const BossObjectsScreen()
      : _isBoss && section.path == '/boss/equipment'
      ? const BossEquipmentScreen()
      : _isBoss && section.path == '/boss/notes'
      ? const BossNotesScreen()
      : _isBoss && section.path == '/boss/workers'
      ? const WorkersDirectoryScreen()
      : !_isBoss && section.path == '/admin/workers'
      ? const WorkersDirectoryScreen(manage: true)
      : !_isBoss && section.path == '/admin/payroll'
      ? const AdminPayrollScreen()
      : !_isBoss && section.path == '/admin/expenses'
      ? const AdminExpensesScreen()
      : !_isBoss && section.path == '/admin/documents'
      ? const AdminDocumentsScreen()
      : !_isBoss &&
            (section.path == '/admin/attendance-summary' ||
                section.path == '/admin/attendance')
      ? const AttendanceDayScreen()
      : _isBoss &&
            (section.path == '/boss/finance' || section.path == '/boss/ledger')
      ? BossFinanceScreen(
          key: ValueKey(section.path),
          ledger: section.path == '/boss/ledger',
        )
      : _isBoss && bossResources.containsKey(section.path)
      ? AdminResourceScreen(
          key: ValueKey(section.path),
          resource: bossResources[section.path]!,
        )
      : !_isBoss && adminResources.containsKey(section.path)
      ? AdminResourceScreen(
          key: ValueKey(section.path),
          resource: adminResources[section.path]!,
        )
      : _DataSection(section: section);
}

class PanelBottomBar extends StatelessWidget {
  const PanelBottomBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.destinations,
  });
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<NavigationDestination> destinations;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enlarged =
        MediaQuery.sizeOf(context).width < 380 &&
        MediaQuery.textScalerOf(context).scale(10) > 13;
    final highContrast = MediaQuery.highContrastOf(context);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: highContrast ? 0 : AppEffects.navigationBlur,
          sigmaY: highContrast ? 0 : AppEffects.navigationBlur,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow.withValues(
              alpha: highContrast ? 1 : AppEffects.navigationOpacity,
            ),
            border: Border(
              top: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: .5),
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: NavigationBarTheme(
              data: theme.navigationBarTheme.copyWith(
                height: AppSizes.navigationHeight,
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                indicatorColor: theme.colorScheme.primary,
                indicatorShape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                iconTheme: WidgetStateProperty.resolveWith(
                  (states) => IconThemeData(
                    color: states.contains(WidgetState.selected)
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurfaceVariant,
                    size: 21,
                  ),
                ),
                labelTextStyle: WidgetStateProperty.resolveWith(
                  (states) => theme.textTheme.labelSmall!.copyWith(
                    color: states.contains(WidgetState.selected)
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                    fontSize: enlarged ? 9.5 : 11,
                    height: 1.2,
                    fontWeight: states.contains(WidgetState.selected)
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ),
              child: NavigationBar(
                animationDuration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                elevation: 0,
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                selectedIndex: selectedIndex,
                onDestinationSelected: onSelected,
                destinations: [
                  for (final destination in destinations)
                    Semantics(
                      label: destination.label,
                      child: NavigationDestination(
                        icon: destination.icon,
                        selectedIcon: destination.selectedIcon,
                        tooltip: destination.label,
                        label: enlarged
                            ? _compactNavigationLabel(destination.label)
                            : destination.label,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _compactNavigationLabel(String label) =>
    const {
      'Сотрудники': 'Люди',
      'Финансы': 'Деньги',
      'Главная': 'Домой',
      'Календарь': 'Даты',
      'Профиль': 'Я',
      'Қызметкерлер': 'Топ',
      'Қаржы': 'Қаржы',
      'Басты бет': 'Басты',
      'Күнтізбе': 'Күндер',
    }[label] ??
    label;

class _ManagementDrawer extends ConsumerWidget {
  const _ManagementDrawer({
    required this.sections,
    required this.selected,
    required this.isBoss,
    required this.onClose,
    required this.onSelected,
  });
  final List<_PanelSection> sections;
  final int selected;
  final bool isBoss;
  final VoidCallback onClose;
  final ValueChanged<int> onSelected;

  String _group(_PanelSection section) {
    final path = section.path ?? '';
    if (path.contains('bank-accounts') ||
        path.contains('finance') ||
        path.contains('expenses') ||
        path.contains('revenues') ||
        path.contains('ledger') ||
        path.contains('tariffs')) {
      return 'Финансы';
    }
    if (path.contains('audit') ||
        path.contains('administrators') ||
        path.contains('support') ||
        path.contains('contacts') ||
        path == '/chats') {
      return 'Связь и управление';
    }
    return 'Работа и команда';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).value;
    final name = user?.fullName?.trim();
    final display = name != null && name.isNotEmpty ? name : user?.phone;
    return Drawer(
      key: const Key('management_sections_drawer'),
      width: (MediaQuery.sizeOf(context).width - AppSpacing.xxl).clamp(
        0.0,
        360.0,
      ),
      backgroundColor: theme.colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(
          right: Radius.circular(AppRadius.xl),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          ColoredBox(
            color: AppColors.navigation,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(child: _PanelLogo()),
                        IconButton(
                          tooltip: MaterialLocalizations.of(context)
                              .closeButtonTooltip,
                          onPressed: onClose,
                          style: IconButton.styleFrom(
                            foregroundColor: AppColors.onNavigation,
                          ),
                          icon: const Icon(LucideIcons.x, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (display != null) ...[
                      Text(
                        display,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.onNavigation,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    AppText(
                      isBoss ? 'Руководитель' : 'Администратор',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.navigationMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: AppText('Бөлімдер', style: theme.textTheme.titleSmall),
          ),
          for (final group in [
            'Работа и команда',
            'Финансы',
            'Связь и управление',
          ]) ...[
            if (sections.any((section) => _group(section) == group)) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: AppText(
                  group,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (var index = 0; index < sections.length; index++)
                if (_group(sections[index]) == group)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs / 2,
                    ),
                    child: ListTile(
                      key: ValueKey('drawer_section_$index'),
                      minTileHeight: AppSizes.touchTarget,
                      minLeadingWidth: AppSpacing.lg,
                      horizontalTitleGap: AppSpacing.md,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: index == selected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Icon(
                          sections[index].icon,
                          size: 19,
                          color: index == selected
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      title: AppText(
                        sections[index].label,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: index == selected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurface,
                          fontWeight: index == selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      selected: selected == index,
                      selectedTileColor: theme.colorScheme.primaryContainer,
                      trailing: index == selected
                          ? Icon(
                              LucideIcons.chevronRight,
                              size: 16,
                              color: theme.colorScheme.primary,
                            )
                          : null,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      onTap: () => onSelected(index),
                    ),
                  ),
            ],
          ],
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                'Atlas Holding',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavigationContent extends StatelessWidget {
  const _NavigationContent({
    required this.sections,
    required this.selected,
    required this.roleLabel,
    required this.onSelected,
  });

  final List<_PanelSection> sections;
  final int selected;
  final String roleLabel;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: _PanelLogo(),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: AppText(
          roleLabel,
          style: TextStyle(
            color: AppColors.navigationMuted,
            fontSize: 12,
            letterSpacing: .7,
          ),
        ),
      ),
      Expanded(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: sections.length,
          itemBuilder: (context, index) {
            final item = sections[index];
            final active = index == selected;
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Material(
                color: active ? AppColors.onNavigation : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: ListTile(
                  tileColor: Colors.transparent,
                  minTileHeight: 48,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  visualDensity: VisualDensity.compact,
                  selected: active,
                  onTap: () => onSelected(index),
                  leading: Icon(
                    item.icon,
                    size: 21,
                    color: active
                        ? AppColors.navigation
                        : AppColors.navigationMuted,
                  ),
                  title: AppText(
                    item.label,
                    style: TextStyle(
                      color: active
                          ? AppColors.navigation
                          : AppColors.onNavigation,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      Padding(
        padding: EdgeInsets.all(24),
        child: AppText(
          'Atlas Holding  •  ішкі жүйе',
          style: TextStyle(color: AppColors.navigationMuted, fontSize: 11),
        ),
      ),
    ],
  );
}

class _PanelLogo extends StatelessWidget {
  const _PanelLogo();
  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      colorScheme: Theme.of(context).colorScheme
          .copyWith(primary: AppColors.onNavigation),
      textTheme: Theme.of(context).textTheme.apply(
        bodyColor: AppColors.onNavigation,
        displayColor: AppColors.onNavigation,
      ),
    ),
    child: const AppBrand(compact: true),
  );
}

class PanelHeader extends StatelessWidget {
  const PanelHeader({
    super.key,
    required this.title,
    required this.roleLabel,
    required this.compact,
    required this.onLogout,
    this.onOpenApprovals,
    this.onOpenMenu,
    this.dark = false,
  });

  final String title;
  final String roleLabel;
  final bool compact;
  final VoidCallback onLogout;
  final VoidCallback? onOpenApprovals;
  final VoidCallback? onOpenMenu;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: dark ? AppColors.executiveHeader : theme.colorScheme.surface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          compact ? AppSpacing.lg : AppSpacing.xl,
          AppSpacing.md,
          compact ? AppSpacing.md : AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Row(
          children: [
            if (onOpenMenu != null) ...[
              IconButton(
                key: const Key('panel_open_drawer'),
                tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
                onPressed: onOpenMenu,
                icon: Icon(LucideIcons.menu, color: dark ? Colors.white : null),
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
            Expanded(
              child: dark
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AppText(
                        title,
                        maxLines: 1,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    )
                  : AppText(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge,
                    ),
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton(
              key: const Key('panel_notifications'),
              tooltip: tr(context, 'Уведомления'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      NotificationInboxScreen(onOpenApprovals: onOpenApprovals),
                ),
              ),
              icon: Icon(
                LucideIcons.bell,
                size: 23,
                color: dark ? Colors.white : null,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            _HeaderProfileMenu(
              roleLabel: roleLabel,
              onLogout: onLogout,
              dark: dark,
            ),
          ],
        ),
      ),
    );
  }
}

enum _HeaderAction { profile, logout }

class _HeaderProfileMenu extends StatelessWidget {
  const _HeaderProfileMenu({
    required this.roleLabel,
    required this.onLogout,
    required this.dark,
  });

  final String roleLabel;
  final VoidCallback onLogout;
  final bool dark;

  @override
  Widget build(BuildContext context) => PopupMenuButton<_HeaderAction>(
    key: const Key('panel_profile_menu'),
    tooltip: tr(context, 'Профиль'),
    offset: const Offset(0, AppSpacing.sm),
    constraints: const BoxConstraints(
      minWidth: AppSizes.recordCompactWidth,
      maxWidth: AppSizes.recordCompactWidth + AppSpacing.xxl,
    ),
    color: Theme.of(context).colorScheme.surface,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      side: BorderSide(
        color: Theme.of(context).colorScheme.outlineVariant
            .withValues(alpha: .5),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    position: PopupMenuPosition.under,
    onSelected: (action) {
      switch (action) {
        case _HeaderAction.profile:
          openSecurity(context);
        case _HeaderAction.logout:
          onLogout();
      }
    },
    icon: Icon(
      LucideIcons.userRound,
      size: 23,
      color: dark ? Colors.white : null,
    ),
    itemBuilder: (_) => [
      PopupMenuItem<_HeaderAction>(
        enabled: false,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Row(
          children: [
            Container(
              width: AppSpacing.xl,
              height: AppSpacing.xl,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(
                LucideIcons.userRound,
                size: AppSpacing.md,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppText(
                roleLabel,
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
              ),
            ),
          ],
        ),
      ),
      const PopupMenuDivider(height: AppSpacing.sm),
      PopupMenuItem(
        value: _HeaderAction.profile,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Row(
          children: [
            Icon(
              LucideIcons.shieldCheck,
              size: 18,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppText(
                'Профиль и безопасность',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
      PopupMenuItem(
        value: _HeaderAction.logout,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Row(
          children: [
            Icon(
              LucideIcons.logOut,
              size: 18,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: AppText(
                'Выйти',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Overview extends StatelessWidget {
  const _Overview({
    required this.isBoss,
    required this.sections,
    required this.onSelected,
  });
  final bool isBoss;
  final List<_PanelSection> sections;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) {
    void open(String path) {
      final index = sections.indexWhere((section) => section.path == path);
      if (index >= 0) onSelected(index);
    }

    return isBoss
        ? BossHomeOverview(onOpen: open)
        : AdminHomeOverview(onOpen: open);
  }
}

class _DataSection extends ConsumerWidget {
  const _DataSection({required this.section});
  final _PanelSection section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = managementListProvider(section.path!);
    return ref
        .watch(provider)
        .when(
          loading: () => const _LoadingList(),
          error: (_, _) => _PanelMessage(
            icon: LucideIcons.cloudOff,
            title: 'Деректерді жүктеу мүмкін болмады',
            action: FilledButton.icon(
              onPressed: () => ref.invalidate(provider),
              icon: const Icon(LucideIcons.refreshCw),
              label: const AppText('Қайталау'),
            ),
          ),
          data: (items) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(provider);
              await ref.read(provider.future);
            },
            child: items.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 160),
                      _PanelMessage(
                        icon: LucideIcons.inbox,
                        title: 'Әзірге деректер жоқ',
                      ),
                    ],
                  )
                : _ResponsiveDataList(items: items),
          ),
        );
  }
}

class _ResponsiveDataList extends StatelessWidget {
  const _ResponsiveDataList({required this.items});
  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 1150
          ? 3
          : constraints.maxWidth >= 720
          ? 2
          : 1;
      if (columns == 1) {
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: items.length,
          separatorBuilder: (_, _) => ColoredBox(
            color: AppColors.surfaceContainerLow,
            child: Divider(height: .5, thickness: .5, indent: 16),
          ),
          itemBuilder: (_, index) => ClipRRect(
            borderRadius: BorderRadius.vertical(
              top: index == 0 ? const Radius.circular(12) : Radius.zero,
              bottom: index == items.length - 1
                  ? const Radius.circular(12)
                  : Radius.zero,
            ),
            child: _DataCard(item: items[index]),
          ),
        );
      }
      return GridView.builder(
        padding: const EdgeInsets.all(24),
        physics: const AlwaysScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          mainAxisExtent: 180,
        ),
        itemCount: items.length,
        itemBuilder: (context, index) => _DataCard(item: items[index]),
      );
    },
  );
}

class _DataCard extends StatelessWidget {
  const _DataCard({required this.item});
  final Map<String, dynamic> item;

  static const _titleKeys = [
    'full_name',
    'name',
    'title',
    'employee_id',
    'category',
    'currency',
    'status',
  ];

  @override
  Widget build(BuildContext context) {
    final titleEntry = _titleKeys
        .where((key) => item[key] != null && '${item[key]}'.isNotEmpty)
        .map((key) => MapEntry(key, item[key]))
        .firstOrNull;
    final title = titleEntry == null ? 'Жазба' : '${titleEntry.value}';
    final details = item.entries
        .where(
          (entry) =>
              entry.key != 'id' &&
              entry.key != 'city_id' &&
              entry.key != titleEntry?.key &&
              entry.value != null &&
              '${entry.value}'.isNotEmpty,
        )
        .take(4)
        .toList();
    return Card(
      color: AppColors.surfaceContainerLow,
      shape: const RoundedRectangleBorder(),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: AppText(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            for (final entry in details)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  children: [
                    SizedBox(
                      width: 92,
                      child: AppText(
                        _humanize(entry.key),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Expanded(
                      child: AppText(
                        _displayValue(entry.value),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _displayValue(dynamic value) {
    if (value is bool) return value ? 'Иә' : 'Жоқ';
    if (value is List) return '${value.length} элемент';
    if (value is Map) return 'Толығырақ';
    return const {
          'Belgorod': 'Белгород',
          'Kursk': 'Курск',
          'Lipetsk': 'Липецк',
          'Oryol': 'Орёл',
          'Orel': 'Орёл',
          'Voronezh': 'Воронеж',
          'ACTIVE': 'Активен',
          'INACTIVE': 'Неактивен',
          'ARCHIVED': 'В архиве',
        }['$value'] ??
        '$value';
  }

  String _humanize(String key) =>
      const {
        'phone': 'Телефон',
        'employee_id': 'Табель №',
        'city': 'Қала',
        'city_name': 'Город',
        'serial_number': 'Серийный номер',
        'available_quantity': 'В наличии',
        'address': 'Адрес',
        'status': 'Статус',
        'amount': 'Сома',
        'currency': 'Валюта',
        'expense_date': 'Күні',
        'period': 'Кезең',
        'quantity': 'Саны',
        'object_name': 'Объект',
        'created_at': 'Құрылды',
      }[key] ??
      key.replaceAll('_', ' ');
}

class _LoadingList extends StatelessWidget {
  const _LoadingList();
  @override
  Widget build(BuildContext context) => ListView.builder(
    padding: const EdgeInsets.all(24),
    itemCount: 5,
    itemBuilder: (_, index) => Container(
      height: 88,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.outlineVariant.withValues(alpha: .7),
        borderRadius: BorderRadius.circular(18),
      ),
    ),
  );
}

class _PanelMessage extends StatelessWidget {
  const _PanelMessage({required this.icon, required this.title, this.action});
  final IconData icon;
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 42, color: AppColors.onSurfaceVariant),
          const SizedBox(height: 14),
          AppText(title, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    ),
  );
}

class _PanelSection {
  const _PanelSection(this.label, this.icon, [this.path]);
  final String label;
  final IconData icon;
  final String? path;
}
