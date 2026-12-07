import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/widgets/employee_photo.dart';
import '../../core/widgets/lazy_record_list.dart';
import '../../core/widgets/record_card.dart';
import '../../core/widgets/record_details_sheet.dart';
import 'management_repository.dart';

enum _StockFilter { all, available, unavailable }

class BossEquipmentScreen extends ConsumerStatefulWidget {
  const BossEquipmentScreen({super.key});

  @override
  ConsumerState<BossEquipmentScreen> createState() =>
      _BossEquipmentScreenState();
}

class _BossEquipmentScreenState extends ConsumerState<BossEquipmentScreen> {
  final _search = TextEditingController();
  _StockFilter _filter = _StockFilter.all;
  static const _path = '/boss/equipment';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = managementListProvider(_path);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.contentWidth),
        child: ref
            .watch(provider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => _EquipmentMessage(
                icon: LucideIcons.cloudOff,
                message: 'Не удалось загрузить оборудование',
                action: FilledButton.icon(
                  onPressed: () => ref.invalidate(provider),
                  icon: const Icon(LucideIcons.refreshCw),
                  label: const AppText('Повторить'),
                ),
              ),
              data: (items) {
                final query = _normalize(_search.text.trim());
                final filtered = items.where((item) {
                  final matches = _normalize(
                    '${item['name']} ${item['serial_number'] ?? ''}',
                  ).contains(query);
                  final quantity = _quantity(item);
                  return matches &&
                      switch (_filter) {
                        _StockFilter.all => true,
                        _StockFilter.available => quantity > 0,
                        _StockFilter.unavailable => quantity == 0,
                      };
                }).toList();
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(provider);
                    await ref.read(provider.future);
                  },
                  child: LazyRecordList(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    header: [
                      TextField(
                        key: const ValueKey('equipment-search'),
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Название или серийный номер',
                          prefixIcon: const Icon(LucideIcons.search),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: tr(context, 'Очистить поиск'),
                                  icon: const Icon(LucideIcons.x),
                                  onPressed: () => setState(_search.clear),
                                ),
                        ).localized(context),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final option in const {
                            _StockFilter.all: 'Все',
                            _StockFilter.available: 'В наличии',
                            _StockFilter.unavailable: 'Нет в наличии',
                          }.entries)
                            ChoiceChip(
                              key: ValueKey(
                                'equipment-filter-${option.key.name}',
                              ),
                              label: AppText(option.value),
                              selected: _filter == option.key,
                              onSelected: (_) =>
                                  setState(() => _filter = option.key),
                            ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.md,
                        ),
                        child: AppText(
                          'Позиций: ${filtered.length}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ),
                      if (filtered.isEmpty)
                        _EquipmentMessage(
                          icon: LucideIcons.packageSearch,
                          message: items.isEmpty
                              ? 'Оборудование пока не добавлено'
                              : 'Оборудование не найдено',
                          action: items.isEmpty
                              ? null
                              : TextButton(
                                  onPressed: () => setState(() {
                                    _search.clear();
                                    _filter = _StockFilter.all;
                                  }),
                                  child: const AppText(
                                    'Сбросить поиск и фильтры',
                                  ),
                                ),
                        ),
                    ],
                    itemCount: filtered.length,
                    itemBuilder: (_, index) =>
                        _EquipmentRow(item: filtered[index]),
                  ),
                );
              },
            ),
      ),
    );
  }
}

String _normalize(String text) => text.toLowerCase().replaceAll('ё', 'е');
int _quantity(Map<String, dynamic> item) =>
    (item['available_quantity'] as num).toInt();

class _EquipmentRow extends StatelessWidget {
  const _EquipmentRow({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final quantity = _quantity(item);
    final serial = item['serial_number'] as String?;
    final name = item['name'] as String;
    return RecordCard(
      leading: SizedBox.square(
        dimension: AppSizes.equipmentThumbnail,
        child: _EquipmentPhoto(url: item['photo_url'] as String?, name: name),
      ),
      title: AppText(name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: AppText(
        [
          if (serial != null && serial.isNotEmpty) serial,
          tr(context, quantity > 0 ? 'В наличии' : 'Нет в наличии'),
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      status: '$quantity ${tr(context, 'шт.')}',
      onTap: () => showRecordDetailsSheet(
        context: context,
        title: name,
        builder: (_) => _EquipmentDetails(item: item),
      ),
    );
  }
}

class _EquipmentPhoto extends StatelessWidget {
  const _EquipmentPhoto({required this.url, required this.name});
  final String? url;
  final String name;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${tr(context, 'Фото оборудования')}: $name',
    image: true,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        child: EmployeePhoto(
          url: url,
          fit: BoxFit.contain,
          fallback: Center(
            child: Icon(
              LucideIcons.wrench,
              size: AppSpacing.lg,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    ),
  );
}

class _EquipmentDetails extends StatelessWidget {
  const _EquipmentDetails({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if ((item['photo_url'] as String?)?.isNotEmpty == true) ...[
          AspectRatio(
            aspectRatio: AppSizes.equipmentPreviewRatio,
            child: _EquipmentPhoto(
              url: item['photo_url'] as String?,
              name: item['name'] as String,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        RecordDetailField(
          label: 'Серийный номер',
          value: item['serial_number'] as String? ?? 'Не указан',
        ),
        RecordDetailField(
          label: 'Цена за единицу',
          value: item['price'] == null
              ? 'Не указана'
              : '${item['price']} ${item['currency'] ?? 'RUB'}',
        ),
        RecordDetailField(
          label: 'В наличии',
          value: '${_quantity(item)} ${tr(context, 'шт.')}',
        ),
      ],
    ),
  );
}

class _EquipmentMessage extends StatelessWidget {
  const _EquipmentMessage({
    required this.icon,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(height: AppSpacing.md),
        AppText(message, textAlign: TextAlign.center),
        if (action != null) ...[const SizedBox(height: AppSpacing.sm), action!],
      ],
    ),
  );
}
