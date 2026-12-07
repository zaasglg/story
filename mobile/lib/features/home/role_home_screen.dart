import 'public_directory_screen.dart';
import 'worker_profile_content.dart';
import 'worker_salary_account.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'management_panel_screen.dart' show PanelHeader, PanelBottomBar;
import '../../app/theme.dart';
import '../../app/design_tokens.dart';
import '../../core/views/widgets/app_brand.dart';

import '../auth/application/auth_controller.dart';
import '../auth/domain/auth_user.dart';
import '../workforce/data/workforce_repository.dart';
import '../workforce/domain/worker_summary.dart';
import '../operations/work_screen.dart';
import '../operations/pass_scanner_screen.dart';
import '../operations/attendance_screen.dart';
import '../../core/widgets/employee_photo.dart';
import '../operations/calendar_screen.dart';
import '../operations/equipment_screen.dart';
import '../operations/finance_screen.dart';
import '../operations/communications_screen.dart';
import '../operations/pass_rating_screen.dart';
import '../operations/support_screen.dart';
import '../operations/emergency_screen.dart';
import 'worker_dashboard.dart';
import '../operations/production_screen.dart';
import '../news/presentation/news_feed_screen.dart';

class RoleHomeScreen extends ConsumerStatefulWidget {
  const RoleHomeScreen({required this.expectedRole, super.key});

  final UserRole expectedRole;

  @override
  ConsumerState<RoleHomeScreen> createState() => _RoleHomeScreenState();
}

class _RoleHomeScreenState extends ConsumerState<RoleHomeScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selected = 0;
  final _visited = <int>{0};

  @override
  void initState() {
    super.initState();
    if (widget.expectedRole == UserRole.worker) {
      _selected = 11;
      _visited
        ..clear()
        ..add(11);
    }
  }

  void _select(int index) => setState(() {
    _selected = index;
    _visited.add(index);
  });
  bool get _worker => widget.expectedRole == UserRole.worker;
  List<int> get _primary => _worker ? [11, 2, 6, 9, 0] : [0, 9, 6, 1, 4];
  List<String> get _labels => _worker
      ? [
          'Менің профилім',
          'Менің бригадам',
          'Жұмыс',
          'Күнтізбе',
          'Жабдық',
          'Қаржы',
          'Рұқсат',
          'Рейтинг',
          'Хабарландыру',
          'Чат',
          'Қолдау',
          'Главная',
          'История смен',
          'Сотрудники',
          'Контакты организации',
          'Новости',
        ]
      : [
          'Сегодня',
          'Объекты',
          'Расписание',
          'Уведомления',
          'Чат',
          'Поддержка',
          'Команда',
          'Контакты организации',
          'Новости',
          'QR-сканер',
          'Мой пропуск',
        ];
  List<IconData> get _icons => _worker
      ? [
          LucideIcons.user,
          LucideIcons.users,
          LucideIcons.briefcase,
          LucideIcons.calendar,
          LucideIcons.wrench,
          LucideIcons.wallet,
          LucideIcons.qrCode,
          LucideIcons.star,
          LucideIcons.bell,
          LucideIcons.messageCircle,
          LucideIcons.headset,
          LucideIcons.house,
          LucideIcons.clock,
          LucideIcons.users,
          LucideIcons.contact,
          LucideIcons.newspaper,
        ]
      : [
          LucideIcons.users,
          LucideIcons.building2,
          LucideIcons.calendar,
          LucideIcons.bell,
          LucideIcons.messageCircle,
          LucideIcons.headset,
          LucideIcons.users,
          LucideIcons.contact,
          LucideIcons.newspaper,
          LucideIcons.qrCode,
          LucideIcons.contact,
        ];

  Future<void> _more() async => _scaffoldKey.currentState?.openDrawer();

  @override
  Widget build(BuildContext context) {
    final pages = _worker
        ? <Widget>[
            ...const <Widget>[
              _OwnProfileTab(),
              _OwnBrigadeTab(),
              ProductionScreen(),
              ScheduleCalendar(path: '/workers/me/schedules'),
              OwnEquipmentScreen(),
              OwnFinanceScreen(),
              PassRatingScreen(isPass: true),
              PassRatingScreen(isPass: false),
              CommunicationsScreen(notifications: true),
              CommunicationsScreen(notifications: false, canOpenManager: true),
              SupportScreen(),
            ],
            WorkerDashboard(
              onWork: () => _select(2),
              onCalendar: () => _select(3),
              onPass: () => _select(6),
              onChat: () => _select(9),
              onMore: _more,
            ),
            const AttendanceScreen(),
            const PublicDirectoryScreen(),
            const PublicDirectoryScreen(contacts: true),
            const NewsFeedScreen(role: UserRole.worker),
          ]
        : <Widget>[
            AttendanceScreen(master: true, onDirectory: () => _select(6)),
            _MasterObjectsTab(),
            ScheduleCalendar(path: '/master/schedules'),
            CommunicationsScreen(notifications: true),
            CommunicationsScreen(notifications: false),
            SupportScreen(),
            const _MasterTeamTab(),
            const PublicDirectoryScreen(contacts: true),
            const NewsFeedScreen(role: UserRole.master),
            const PassScannerScreen(master: true),
            const PassRatingScreen(isPass: true),
          ];
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        key: _scaffoldKey,
        drawer: Drawer(
          width:
              MediaQuery.sizeOf(context).width * .88 > AppSizes.contentWidth / 2
              ? AppSizes.contentWidth / 2
              : MediaQuery.sizeOf(context).width * .88,
          backgroundColor: AppColors.surfaceContainerLow,
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  color: AppColors.executiveHeader,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Atlas Holding',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.onNavigation,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppText(
                        _worker ? 'Работник' : 'Мастер',
                        style: TextStyle(color: AppColors.navigationMuted),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: AppText('Бөлімдер'),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    itemCount: _labels.length,
                    itemBuilder: (drawerContext, index) => ListTile(
                      key: ValueKey('role_drawer_section_$index'),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      selected: _selected == index,
                      selectedTileColor: AppColors.primary.withValues(
                        alpha: .09,
                      ),
                      selectedColor: AppColors.primary,
                      leading: Icon(_icons[index]),
                      title: AppText(_labels[index]),
                      onTap: () {
                        Navigator.pop(drawerContext);
                        _select(index);
                      },
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(LucideIcons.phone, color: AppColors.error),
                  title: const AppText('Шұғыл байланыс: 112'),
                  onTap: () {
                    _scaffoldKey.currentState?.closeDrawer();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const EmergencyScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        backgroundColor: AppColors.executiveHeader,
        extendBody: !wide,
        bottomNavigationBar: wide
            ? null
            : PanelBottomBar(
                selectedIndex: _primary.contains(_selected)
                    ? _primary.indexOf(_selected)
                    : 0,
                onSelected: (index) => _select(_primary[index]),
                destinations: [
                  for (final index in _primary)
                    NavigationDestination(
                      icon: Icon(_icons[index]),
                      label: tr(
                        context,
                        !_worker && index == 0
                            ? 'Сегодня'
                            : _worker && index == 0
                            ? 'Профиль'
                            : _labels[index],
                      ),
                    ),
                ],
              ),
        body: SafeArea(
          child: Row(
            children: [
              if (wide)
                NavigationRail(
                  extended: true,
                  backgroundColor: AppColors.navigation,
                  indicatorColor: AppColors.onNavigation,
                  selectedIconTheme: IconThemeData(color: AppColors.navigation),
                  unselectedIconTheme: IconThemeData(
                    color: AppColors.navigationMuted,
                  ),
                  selectedLabelTextStyle: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(
                        color: AppColors.onNavigation,
                        fontWeight: FontWeight.w700,
                      ),
                  unselectedLabelTextStyle: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(color: AppColors.navigationMuted),
                  selectedIndex: _primary.contains(_selected)
                      ? _primary.indexOf(_selected)
                      : null,
                  onDestinationSelected: (index) => _select(_primary[index]),
                  leading: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: Theme.of(context).colorScheme
                            .copyWith(primary: AppColors.onNavigation),
                        textTheme: Theme.of(context).textTheme.apply(
                          bodyColor: AppColors.onNavigation,
                          displayColor: AppColors.onNavigation,
                        ),
                      ),
                      child: const AppBrand(compact: true),
                    ),
                  ),
                  trailing: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.onNavigation,
                      ),
                      onPressed: _more,
                      icon: const Icon(LucideIcons.layoutGrid),
                      label: const AppText('Бөлімдер'),
                    ),
                  ),
                  destinations: [
                    for (final index in _primary)
                      NavigationRailDestination(
                        icon: Icon(_icons[index]),
                        label: AppText(
                          _worker && index == 0
                              ? 'Профиль'
                              : !_worker && index == 0
                              ? 'Сегодня'
                              : _labels[index],
                        ),
                      ),
                  ],
                ),
              Expanded(
                child: Column(
                  children: [
                    PanelHeader(
                      onOpenMenu: _more,
                      dark: true,
                      title: _labels[_selected],
                      roleLabel: _worker ? 'Работник' : 'Мастер',
                      compact: true,
                      onLogout: () =>
                          ref.read(authControllerProvider.notifier).logout(),
                    ),
                    Expanded(
                      child: Material(
                        color: AppColors.surface,
                        child: IndexedStack(
                          index: _selected,
                          children: [
                            for (var index = 0; index < pages.length; index++)
                              _visited.contains(index)
                                  ? TickerMode(
                                      enabled: index == _selected,
                                      child: ExcludeFocus(
                                        excluding: index != _selected,
                                        child: pages[index],
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OwnProfileTab extends ConsumerWidget {
  const _OwnProfileTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _AsyncBody<WorkerSummary>(
      value: ref.watch(ownProfileProvider),
      onRefresh: () {
        ref.invalidate(ownSalaryAccountProvider);
        return ref.refresh(ownProfileProvider.future);
      },
      builder: (item) => WorkerProfileContent(
        profile: item,
        cityLabel: item.city == null ? null : _cityName(item.city!),
      ),
    );
  }
}

class _OwnBrigadeTab extends ConsumerWidget {
  const _OwnBrigadeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _WorkerList(
      value: ref.watch(ownBrigadeProvider),
      onRefresh: () => ref.refresh(ownBrigadeProvider.future),
      showEmployeeId: false,
    );
  }
}

class _MasterTeamTab extends ConsumerStatefulWidget {
  const _MasterTeamTab();

  @override
  ConsumerState<_MasterTeamTab> createState() => _MasterTeamTabState();
}

class _MasterTeamTabState extends ConsumerState<_MasterTeamTab> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final team = ref.watch(masterTeamProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText(
                'Моя команда · ${team.asData?.value.length ?? 0}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              const AppText(
                'Сотрудники ваших бригад. Откройте карточку, чтобы посмотреть рабочие дни.',
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const Key('master_team_search'),
                decoration: const InputDecoration(
                  hintText: 'Имя, бригада или объект',
                  prefixIcon: Icon(LucideIcons.search),
                ),
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
              ),
            ],
          ),
        ),
        Expanded(
          child: _WorkerList(
            value: team.whenData(
              (workers) => workers
                  .where(
                    (worker) =>
                        [
                              worker.fullName,
                              worker.employeeId,
                              worker.city,
                              worker.brigadeName,
                              worker.objectName,
                            ]
                            .whereType<String>()
                            .join(' ')
                            .toLowerCase()
                            .contains(_query),
                  )
                  .toList(),
            ),
            onRefresh: () => ref.refresh(masterTeamProvider.future),
            showEmployeeId: true,
          ),
        ),
      ],
    );
  }
}

class _WorkerList extends StatelessWidget {
  const _WorkerList({
    required this.value,
    required this.onRefresh,
    required this.showEmployeeId,
  });

  final AsyncValue<List<WorkerSummary>> value;
  final Future<void> Function() onRefresh;
  final bool showEmployeeId;

  @override
  Widget build(BuildContext context) {
    return _AsyncBody<List<WorkerSummary>>(
      value: value,
      onRefresh: onRefresh,
      builder: (workers) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSizes.navigationHeight + AppSpacing.xl,
        ),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: workers.isEmpty ? 1 : workers.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          if (workers.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: AppText(
                'Әзірге қызметкерлер жоқ',
                textAlign: TextAlign.center,
              ),
            );
          }
          final worker = workers[index];
          final isCurrentUser = worker.isSelf;
          final details = [
            if (showEmployeeId && worker.employeeId != null) worker.employeeId!,
            if (worker.city != null) _cityName(worker.city!),
            if (worker.brigadeName != null) worker.brigadeName!,
            if (worker.objectName != null) worker.objectName!,
            if (worker.workStatus != null) directoryStatus(worker.workStatus),
          ].join(' · ');
          return Semantics(
            selected: isCurrentUser,
            label: isCurrentUser
                ? '${worker.fullName}, ${tr(context, 'Вы')}'
                : worker.fullName,
            child: Material(
              color: isCurrentUser
                  ? AppColors.primary.withValues(alpha: .09)
                  : AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.md,
                ),
                onTap: showEmployeeId
                    ? () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            appBar: AppBar(title: AppText(worker.fullName)),
                            body: WorkScreen(
                              path: '/master/team/${worker.id}/work-days',
                            ),
                          ),
                        ),
                      )
                    : null,
                leading: Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isCurrentUser
                        ? AppColors.primary
                        : AppColors.surfaceContainerHigh,
                    shape: BoxShape.circle,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: EmployeePhoto(
                    url: worker.photoUrl,
                    fallback: AppText(
                      worker.fullName
                          .split(RegExp(r'\s+'))
                          .where((word) => word.isNotEmpty)
                          .take(2)
                          .map((word) => word.characters.first)
                          .join(),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: isCurrentUser
                            ? AppColors.onPrimary
                            : AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                trailing: isCurrentUser
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: AppText(
                          'Вы',
                          style: TextStyle(
                            color: AppColors.onPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    : showEmployeeId
                    ? Icon(
                        LucideIcons.chevronRight,
                        size: 16,
                        color: AppColors.onSurfaceVariant,
                      )
                    : null,
                title: AppText(
                  worker.fullName,
                  style: TextStyle(
                    fontWeight: isCurrentUser
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: AppColors.onSurface,
                  ),
                ),
                subtitle: details.isEmpty
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: AppText(details),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MasterObjectsTab extends ConsumerWidget {
  const _MasterObjectsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _AsyncBody<List<WorkObjectSummary>>(
      value: ref.watch(masterObjectsProvider),
      onRefresh: () => ref.refresh(masterObjectsProvider.future),
      builder: (objects) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSizes.navigationHeight + AppSpacing.xl,
        ),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: objects.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    'Мои объекты · ${objects.length}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppText(
                    objects.isEmpty
                        ? 'Назначенные вам объекты появятся здесь'
                        : 'Объекты, на которых работает ваша команда',
                  ),
                ],
              ),
            );
          }
          if (objects.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: AppText(
                'Әзірге объектілер жоқ',
                textAlign: TextAlign.center,
              ),
            );
          }
          final item = objects[index - 1];
          return Material(
            color: AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              leading: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: .09),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(LucideIcons.building2, color: AppColors.primary),
              ),
              title: AppText(
                item.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: AppText(item.address),
              trailing: AppText(
                item.status == 'ACTIVE'
                    ? 'В работе'
                    : item.status == 'ARCHIVED'
                    ? 'В архиве'
                    : item.status,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AsyncBody<T> extends StatelessWidget {
  const _AsyncBody({
    required this.value,
    required this.onRefresh,
    required this.builder,
  });

  final AsyncValue<T> value;
  final Future<void> Function() onRefresh;
  final Widget Function(T value) builder;

  @override
  Widget build(BuildContext context) {
    return value.when(
      data: (data) =>
          RefreshIndicator(onRefresh: onRefresh, child: builder(data)),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: FilledButton.icon(
          onPressed: onRefresh,
          icon: const Icon(LucideIcons.refreshCw),
          label: const AppText('Қайта жүктеу'),
        ),
      ),
    );
  }
}

String _cityName(String name) =>
    const {
      'Kursk': 'Курск',
      'Lipetsk': 'Липецк',
      'Voronezh': 'Воронеж',
      'Belgorod': 'Белгород',
      'Oryol': 'Орёл',
    }[name] ??
    name;

class WebPanelNoticeScreen extends ConsumerWidget {
  const WebPanelNoticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authControllerProvider).value?.role;
    return Scaffold(
      appBar: AppBar(
        title: const AppText('Atlas Holding'),
        actions: [
          IconButton(
            tooltip: tr(context, 'Шығу'),
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
            icon: const Icon(LucideIcons.logOut),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AppText(
            '${role == UserRole.boss ? 'Бастық' : 'Админ'} панелі веб-нұсқада қолжетімді.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
