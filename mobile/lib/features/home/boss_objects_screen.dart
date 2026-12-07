import 'object_details_screen.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../maps/address_map_screen.dart';
import 'admin_resource_screen.dart';
import 'boss_resources.dart';
import 'management_repository.dart';

final objectMapTileProvider = Provider<TileProvider?>((ref) => null);

class ObjectCityMapData {
  const ObjectCityMapData(this.config, this.points);
  final Map<String, dynamic> config;
  final Map<String, LatLng> points;
}

/// Only saved, valid object coordinates may become map pins.
Map<String, LatLng> objectPoints(List<Map<String, dynamic>> objects) {
  final points = <String, LatLng>{};
  for (final item in objects) {
    final lat = item['latitude'];
    final lon = item['longitude'];
    if (lat is num &&
        lon is num &&
        lat.isFinite &&
        lon.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lon >= -180 &&
        lon <= 180) {
      points['${item['id']}'] = LatLng(lat.toDouble(), lon.toDouble());
    }
  }
  return points;
}

final objectCityMapProvider = FutureProvider.autoDispose<ObjectCityMapData>((
  ref,
) async {
  final objects = await ref.watch(
    managementListProvider('/boss/objects').future,
  );
  final config = await ref.watch(addressMapRepositoryProvider).config();
  return ObjectCityMapData(config, objectPoints(objects));
}, retry: (_, _) => null);

class BossObjectsScreen extends ConsumerStatefulWidget {
  const BossObjectsScreen({
    this.cityKey,
    this.cityName,
    this.tileProvider,
    super.key,
  });
  final String? cityKey;
  final String? cityName;
  final TileProvider? tileProvider;
  @override
  ConsumerState<BossObjectsScreen> createState() => _BossObjectsScreenState();
}

class _BossObjectsScreenState extends ConsumerState<BossObjectsScreen> {
  String? _selected;
  @override
  Widget build(BuildContext context) {
    final objects =
        ref.watch(managementListProvider('/boss/objects')).asData?.value ??
        <Map<String, dynamic>>[];
    final missing = objects.length - objectPoints(objects).length;
    final map = _ObjectCityMap(
      objects: objects,
      selected: _selected,
      tileProvider: widget.tileProvider,
      onSelected: (id) async {
        setState(() => _selected = id);
        final item = objects.firstWhere((item) => '${item['id']}' == id);
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                ObjectDetailsScreen(workObject: item, canManage: true),
          ),
        );
        if (mounted) {
          ref.invalidate(managementListProvider('/boss/objects'));
          ref.invalidate(objectCityMapProvider);
        }
      },
    );
    final lower = Column(
      children: [
        if (missing > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: Text(
              '${tr(context, 'Без координат')}: $missing. ${tr(context, 'Выберите точку в форме объекта.')}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Expanded(
          child: AdminResourceScreen(
            resource: bossResources['/boss/objects']!,
            initialCity: widget.cityKey,
          ),
        ),
      ],
    );
    return ColoredBox(
      color: AppColors.executiveHeader,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.lg),
        ),
        child: Material(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 850) {
                return Row(
                  children: [
                    Expanded(flex: 5, child: map),
                    Expanded(flex: 6, child: lower),
                  ],
                );
              }
              return Column(
                children: [
                  SizedBox(
                    height: (constraints.maxHeight * .42).clamp(160.0, 270.0),
                    child: map,
                  ),
                  Expanded(child: lower),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ObjectCityMap extends ConsumerStatefulWidget {
  const _ObjectCityMap({
    required this.objects,
    required this.selected,
    required this.onSelected,
    this.tileProvider,
  });
  final List<Map<String, dynamic>> objects;
  final String? selected;
  final ValueChanged<String> onSelected;
  final TileProvider? tileProvider;
  @override
  ConsumerState<_ObjectCityMap> createState() => _ObjectCityMapState();
}

class _ObjectCityMapState extends ConsumerState<_ObjectCityMap> {
  bool _tilesFailed = false;
  @override
  Widget build(BuildContext context) => ref
      .watch(objectCityMapProvider)
      .when(
        loading: () => ColoredBox(
          color: AppColors.surface,
          child: const Center(child: CircularProgressIndicator()),
        ),
        error: (_, _) => _MapUnavailable(
          onRetry: () => ref.invalidate(objectCityMapProvider),
        ),
        data: (data) {
          if (data.points.isEmpty) {
            return ColoredBox(
              color: AppColors.surface,
              child: const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: AppText(
                    'Координаты объектов не заданы. Выберите точку в форме объекта.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          }
          return Stack(
            children: [
              FlutterMap(
                key: ValueKey(
                  data.points.entries
                      .map((e) => '${e.key}:${e.value}')
                      .join('|'),
                ),
                options: MapOptions(
                  initialCenter: data.points.values.first,
                  initialZoom: 7,
                  initialCameraFit: data.points.length > 1
                      ? CameraFit.bounds(
                          bounds: LatLngBounds.fromPoints(
                            data.points.values.toList(),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 104,
                            vertical: 64,
                          ),
                          maxZoom: 10,
                        )
                      : null,
                  minZoom: 2,
                  maxZoom: 18,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate: data.config['tile_url'] as String,
                    tileProvider:
                        widget.tileProvider ?? ref.watch(objectMapTileProvider),
                    userAgentPackageName: 'kz.alash.m1917',
                    errorTileCallback: (_, _, _) {
                      if (!_tilesFailed && mounted) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) setState(() => _tilesFailed = true);
                        });
                      }
                    },
                  ),
                  MarkerLayer(
                    markers: [
                      for (final item in widget.objects)
                        if (data.points['${item['id']}'] != null)
                          Marker(
                            point: data.points['${item['id']}']!,
                            width:
                                (MediaQuery.sizeOf(context).width / 2 -
                                        AppSpacing.md)
                                    .clamp(130.0, 180.0),
                            height: 64,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                key: ValueKey('object_pin_${item['id']}'),
                                onTap: () => widget.onSelected('${item['id']}'),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.sm,
                                      vertical: AppSpacing.xs,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.sm,
                                      ),
                                      border: Border.all(
                                        color: AppColors.outlineVariant,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          LucideIcons.mapPin,
                                          size: 22,
                                          color:
                                              widget.selected == '${item['id']}'
                                              ? AppColors.error
                                              : AppColors.primary,
                                        ),
                                        const SizedBox(width: AppSpacing.xs),
                                        Flexible(
                                          child: Text(
                                            '${item['name']}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelMedium
                                                ?.copyWith(
                                                  color: AppColors.onSurface,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ],
              ),
              Positioned(
                top: AppSpacing.sm,
                left: AppSpacing.sm,
                right: AppSpacing.sm,
                child: IgnorePointer(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Material(
                      color: Colors.white.withValues(alpha: .94),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        child: AppText(
                          _tilesFailed
                              ? 'Подложка карты недоступна'
                              : 'Объекты на карте',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: AppSpacing.xs,
                right: AppSpacing.xs,
                child: Material(
                  color: Colors.white,
                  child: InkWell(
                    onTap: () => launchUrl(
                      Uri.parse(data.config['attribution_url'] as String),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      child: Text(
                        data.config['attribution'] as String,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
}

class _MapUnavailable extends StatelessWidget {
  const _MapUnavailable({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.surface,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.mapPinned,
              color: AppColors.onSurfaceVariant,
              size: 28,
            ),
            const SizedBox(height: AppSpacing.sm),
            const AppText(
              'Карта недоступна. Объекты доступны в списке.',
              textAlign: TextAlign.center,
            ),
            TextButton(onPressed: onRetry, child: const AppText('Повторить')),
          ],
        ),
      ),
    ),
  );
}
