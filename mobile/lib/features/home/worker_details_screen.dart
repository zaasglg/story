import '../../core/localization/employee_identity.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/employee_pass.dart';
import 'worker_salary_account.dart';
import 'worker_equipment_tab.dart';
import 'worker_permits_tab.dart';
import 'worker_assignment_tab.dart';
import 'worker_work_days_tab.dart';
import 'worker_salary_tab.dart';
import '../operations/documents_screen.dart';

class WorkerDetailsScreen extends StatefulWidget {
  const WorkerDetailsScreen({
    required this.worker,
    this.canEdit = false,
    this.onEdit,
    super.key,
  });

  final Map<String, dynamic> worker;
  final bool canEdit;
  final Future<Map<String, dynamic>?> Function()? onEdit;

  @override
  State<WorkerDetailsScreen> createState() => _WorkerDetailsScreenState();
}

class _WorkerDetailsScreenState extends State<WorkerDetailsScreen> {
  int _tab = 0;
  Map<String, dynamic>? _updated;
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final worker = _updated ?? widget.worker;
    final name = _value(worker['full_name'], fallback: 'Сотрудник');
    final role = _roleLabel(worker['role']);
    final status = _statusLabel(worker['work_status'] ?? worker['status']);

    return Scaffold(
      key: const Key('worker_details_screen'),
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        actions: [
          if (widget.canEdit)
            IconButton(
              tooltip: 'Документы сотрудника',
              icon: const Icon(LucideIcons.files),
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => DocumentsPage(
                    admin: true,
                    ownerId: '${worker['id']}',
                    ownerName: name,
                  ),
                ),
              ),
            ),
          if (widget.onEdit != null)
            IconButton(
              key: const Key('admin_edit_worker'),
              icon: const Icon(LucideIcons.pencil),
              onPressed: _editing
                  ? null
                  : () async {
                      setState(() => _editing = true);
                      try {
                        final updated = await widget.onEdit!();
                        if (mounted && updated != null) {
                          setState(() => _updated = updated);
                        }
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: AppText(
                                'Не удалось загрузить данные сотрудника',
                              ),
                            ),
                          );
                        }
                      } finally {
                        if (mounted) setState(() => _editing = false);
                      }
                    },
            ),
        ],
        backgroundColor: AppColors.executiveHeader,
        foregroundColor: Colors.white,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: AppText(
          'Карточка сотрудника',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          key: Key(
            const [
              'worker_details_profile',
              'worker_details_bank',
              'worker_details_equipment',
              'worker_details_permits',
              'worker_details_assignment',
              'worker_details_work_days',
              'worker_details_salary',
            ][_tab],
          ),
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            _WorkerIdentityCard(
              worker: worker,
              name: name,
              role: role,
              status: status,
            ),
            const SizedBox(height: AppSpacing.md),
            _WorkerDetailsTabs(
              selected: _tab,
              bank: !widget.canEdit,
              onSelected: (value) => setState(() => _tab = value),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_tab == 5) WorkerWorkDaysTab(worker: worker),
            if (_tab == 6) WorkerSalaryTab(workerId: '${worker['id']}'),
            if (_tab == 2)
              WorkerEquipmentTab(
                workerId: '${worker['id']}',
                canManage: widget.canEdit,
              ),
            if (_tab == 3) WorkerPermitsTab(workerId: '${worker['id']}'),
            if (_tab == 4)
              WorkerAssignmentTab(
                workerId: '${worker['id']}',
                onChanged: (value) => setState(() => _updated = value),
              ),
            if (_tab == 1)
              WorkerSalaryAccount(
                workerId: '${worker['id']}',
                workerName: name,
                canEdit: true,
              ),
            if (_tab == 0) ...[
              _DetailsSection(
                title: 'Личные данные',
                children: [
                  _DetailRow(
                    icon: LucideIcons.badgeCheck,
                    label: 'Табель №',
                    value: _value(worker['employee_id']),
                  ),
                  _DetailRow(
                    icon: LucideIcons.phone,
                    label: 'Телефон',
                    value: _value(worker['phone']),
                  ),
                  _DetailRow(
                    icon: LucideIcons.briefcaseBusiness,
                    label: 'Должность',
                    value: _value(worker['position'], fallback: role),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _DetailsSection(
                title: 'Паспортные данные',
                children: [
                  for (final entry in employeeIdentityLabels.entries)
                    _DetailRow(
                      icon: LucideIcons.idCard,
                      label: entry.value,
                      value: employeeIdentityValue(
                        entry.key,
                        worker[entry.key],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _DetailsSection(
                title: 'Место работы',
                children: [
                  _DetailRow(
                    icon: LucideIcons.mapPin,
                    label: 'Город',
                    value: _value(worker['city']),
                  ),
                  _DetailRow(
                    icon: LucideIcons.users,
                    label: 'Бригада',
                    value: _value(
                      worker['brigade_name'] ??
                          (worker['assignment'] as Map?)?['brigade_name'],
                    ),
                  ),
                  _DetailRow(
                    icon: LucideIcons.building2,
                    label: 'Объект',
                    value: _value(
                      worker['object_name'] ??
                          (worker['assignment'] as Map?)?['object_name'],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WorkerDetailsTabs extends StatelessWidget {
  const _WorkerDetailsTabs({
    required this.selected,
    required this.onSelected,
    required this.bank,
  });
  final bool bank;

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    key: ValueKey(selected),
    length: bank ? 4 : 6,
    initialIndex: (bank ? [0, 1, 2, 3] : [0, 4, 5, 6, 2, 3]).indexOf(selected),
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadius.md),
      clipBehavior: Clip.antiAlias,
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.center,
        onTap: (index) =>
            onSelected((bank ? [0, 1, 2, 3] : [0, 4, 5, 6, 2, 3])[index]),
        labelColor: AppColors.executiveHeader,
        unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
        indicatorColor: AppColors.executiveHeader,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
        tabs: [
          const Tab(
            key: Key('worker_detail_tab_profile'),
            child: AppText('Профиль'),
          ),
          if (bank)
            const Tab(
              key: Key('worker_detail_tab_bank'),
              child: AppText('Банк'),
            ),
          if (!bank)
            const Tab(
              key: Key('worker_detail_tab_assignment'),
              child: AppText('Назначение'),
            ),
          if (!bank)
            const Tab(
              key: Key('worker_detail_tab_work_days'),
              child: AppText('Часы и объём'),
            ),
          if (!bank)
            const Tab(
              key: Key('worker_detail_tab_salary'),
              child: AppText('Зарплата'),
            ),
          const Tab(
            key: Key('worker_detail_tab_equipment'),
            child: AppText('Оборудование'),
          ),
          const Tab(
            key: Key('worker_detail_tab_permits'),
            child: AppText('Допуски'),
          ),
        ],
      ),
    ),
  );
}

class _WorkerIdentityCard extends StatelessWidget {
  const _WorkerIdentityCard({
    required this.worker,
    required this.name,
    required this.role,
    required this.status,
  });

  final Map<String, dynamic> worker;
  final String name;
  final String role;
  final String status;

  @override
  Widget build(BuildContext context) {
    return EmployeePass(
      key: const Key('worker_identity_card'),
      data: {...worker, 'full_name': name},
      role: role,
      status: Row(
        children: [
          Icon(
            worker['status'] == 'ACTIVE'
                ? LucideIcons.circleCheck
                : LucideIcons.circlePause,
            color: worker['status'] == 'ACTIVE'
                ? AppColors.success
                : Theme.of(context).colorScheme.onSurfaceVariant,
            size: AppSpacing.md,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(status, style: Theme.of(context).textTheme.labelLarge),
          ),
        ],
      ),
    );
  }
}

class _DetailsSection extends StatelessWidget {
  const _DetailsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    color: Theme.of(context).colorScheme.surfaceContainerLowest,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...children,
        ],
      ),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(value, style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _value(dynamic value, {String fallback = 'Не указано'}) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty ? fallback : text;
}

String _roleLabel(dynamic role) =>
    const {'WORKER': 'Работник', 'MASTER': 'Мастер'}['$role'] ?? 'Сотрудник';

String _statusLabel(dynamic status) =>
    const {
      'VACATION': 'Отпуск',
      'SICK_LEAVE': 'Больничный',
      'DAY_OFF': 'Выходной',
      'ACTIVE': 'Активен',
      'BLOCKED': 'Заблокирован',
      'ARCHIVED': 'В архиве',
    }['$status'] ??
    _value(status);
