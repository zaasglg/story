import 'package:dio/dio.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/localization/localized_widgets.dart';
import '../auth/data/auth_repository.dart';

class MapAddress {
  const MapAddress({required this.address, required this.point});
  final String address;
  final LatLng point;
  factory MapAddress.fromJson(Map<String, dynamic> json) => MapAddress(
    address: json['address'] as String,
    point: LatLng(
      (json['latitude'] as num).toDouble(),
      (json['longitude'] as num).toDouble(),
    ),
  );
}

class AddressMapRepository {
  AddressMapRepository(this.dio);
  final Dio dio;
  Future<Map<String, dynamic>> config() async =>
      (await dio.get<Map<String, dynamic>>('/admin/maps/config')).data!;
  Future<List<MapAddress>> search(String query) =>
      _lookup('/admin/maps/search', {'q': query});
  Future<List<MapAddress>> reverse(LatLng point) => _lookup(
    '/admin/maps/reverse',
    {'latitude': point.latitude, 'longitude': point.longitude},
  );
  Future<List<MapAddress>> _lookup(
    String path,
    Map<String, dynamic> params,
  ) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final response = await dio.get<List<dynamic>>(
          path,
          queryParameters: params,
        );
        return response.data!
            .map(
              (item) =>
                  MapAddress.fromJson(Map<String, dynamic>.from(item as Map)),
            )
            .toList();
      } on DioException catch (error) {
        if (error.response?.statusCode != 429 || attempt >= 1) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 1200));
      }
    }
  }
}

final addressMapRepositoryProvider = Provider(
  (ref) => AddressMapRepository(ref.watch(apiClientProvider).dio),
);

class AddressMapScreen extends ConsumerStatefulWidget {
  const AddressMapScreen({
    this.initial,
    this.query = '',
    this.tileProvider,
    super.key,
  });
  final MapAddress? initial;
  final String query;
  final TileProvider? tileProvider;
  @override
  ConsumerState<AddressMapScreen> createState() => _AddressMapScreenState();
}

class _AddressMapScreenState extends ConsumerState<AddressMapScreen> {
  final _map = MapController();
  final _searchText = TextEditingController();
  final _addressText = TextEditingController();
  Map<String, dynamic>? _config;
  List<MapAddress> _results = [];
  LatLng? _selected;
  LatLng? _pendingCenter;
  String? _error;
  bool _ready = false;
  bool _busy = false;
  bool _tilesFailed = false;
  int _request = 0;
  int _addressRevision = 0;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial?.point;
    _addressText.text = widget.initial?.address ?? '';
    _searchText.text = widget.query.length > 300
        ? widget.query.substring(0, 300)
        : widget.query;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final config = await ref.read(addressMapRepositoryProvider).config();
      if (!mounted) return;
      setState(() {
        _config = config;
        _busy = false;
      });
      if (_selected == null && _searchText.text.trim().length >= 2) {
        await _search();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Не удалось загрузить карту. Повторите попытку.';
        });
      }
    }
  }

  void _center(LatLng point) {
    if (_ready) {
      _map.move(point, 16);
    } else {
      _pendingCenter = point;
    }
  }

  Future<void> _search() async {
    final query = _searchText.text.trim();
    if (query.length < 2) return;
    FocusScope.of(context).unfocus();
    final request = ++_request;
    setState(() {
      _busy = true;
      _error = null;
      _results = [];
    });
    try {
      final results = await ref
          .read(addressMapRepositoryProvider)
          .search(query);
      if (!mounted || request != _request) return;
      setState(() {
        _results = results;
        _busy = false;
        if (results.isEmpty) {
          _error =
              'Адрес не найден. Уточните запрос или выберите точку на карте.';
        }
      });
      if (results.isNotEmpty) _center(results.first.point);
    } catch (_) {
      if (mounted && request == _request) {
        setState(() {
          _busy = false;
          _error = 'Поиск недоступен. Повторите запрос или выберите точку и введите адрес.';
        });
      }
    }
  }

  void _choose(MapAddress place) {
    ++_request;
    setState(() {
      _selected = place.point;
      _addressText.text = place.address;
      _results = [];
      _busy = false;
      _error = null;
    });
    _center(place.point);
    FocusScope.of(context).unfocus();
  }

  Future<void> _pick(LatLng point) async {
    final request = ++_request;
    final revision = ++_addressRevision;
    setState(() {
      _selected = point;
      _results = [];
      _addressText.clear();
      _busy = true;
      _error = null;
    });
    try {
      final places = await ref
          .read(addressMapRepositoryProvider)
          .reverse(point);
      if (!mounted || request != _request) return;
      setState(() {
        _busy = false;
        if (revision == _addressRevision && places.isNotEmpty) {
          _addressText.text = places.first.address;
        }
        if (places.isEmpty) {
          _error = 'Для этой точки адрес не найден. Введите его вручную.';
        }
      });
    } catch (_) {
      if (mounted && request == _request) {
        setState(() {
          _busy = false;
          _error = 'Точка выбрана. Введите адрес вручную или выберите точку ещё раз.';
        });
      }
    }
  }

  @override
  void dispose() {
    ++_request;
    _map.dispose();
    _searchText.dispose();
    _addressText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Выбрать адрес')),
    body: SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _searchText,
              textInputAction: TextInputAction.search,
              maxLength: 300,
              decoration: InputDecoration(
                hintText: 'Город, улица, дом',
                counterText: '',
                prefixIcon: const Icon(LucideIcons.search, size: 20),
                suffixIcon: IconButton(
                  tooltip: 'Найти адрес',
                  onPressed: _config == null || _busy ? null : _search,
                  icon: const Icon(LucideIcons.arrowRight),
                ),
              ),
              onSubmitted: (_) {
                if (_config != null && !_busy) _search();
              },
            ),
          ),
          if (_busy) const LinearProgressIndicator(minHeight: 2),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: AppText(
                      _error!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  if (_config == null)
                    TextButton(
                      onPressed: _busy ? null : _load,
                      child: const AppText('Повторить'),
                    ),
                ],
              ),
            ),
          if (_results.isNotEmpty)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .23,
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _results.length,
                itemBuilder: (context, i) => ListTile(
                  leading: const Icon(LucideIcons.mapPin, size: 20),
                  title: Text(
                    _results[i].address,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _choose(_results[i]),
                ),
              ),
            ),
          Expanded(
            child: _config == null
                ? Center(
                    child: AppText(
                      _busy ? 'Карта загружается' : 'Карта недоступна',
                    ),
                  )
                : Stack(
                    children: [
                      FlutterMap(
                        mapController: _map,
                        options: MapOptions(
                          initialCenter:
                              widget.initial?.point ?? const LatLng(55, 60),
                          initialZoom: widget.initial == null ? 3 : 16,
                          minZoom: 2,
                          maxZoom: 19,
                          interactionOptions: const InteractionOptions(
                            flags:
                                InteractiveFlag.all & ~InteractiveFlag.rotate,
                          ),
                          onMapReady: () {
                            _ready = true;
                            if (_pendingCenter != null) {
                              _center(_pendingCenter!);
                            }
                          },
                          onTap: (_, point) => _pick(point),
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: _config!['tile_url'] as String,
                            userAgentPackageName: 'kz.alash.m1917',
                            tileProvider: widget.tileProvider,
                            errorTileCallback: (_, _, _) {
                              if (!_tilesFailed && mounted) {
                                WidgetsBinding.instance.addPostFrameCallback((
                                  _,
                                ) {
                                  if (mounted) {
                                    setState(() => _tilesFailed = true);
                                  }
                                });
                              }
                            },
                          ),
                          if (_selected != null)
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: _selected!,
                                  width: 48,
                                  height: 48,
                                  alignment: Alignment.topCenter,
                                  child: Icon(
                                    LucideIcons.mapPin,
                                    size: 42,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      Positioned(
                        left: 12,
                        top: 12,
                        right: 12,
                        child: IgnorePointer(
                          child: Material(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: AppText(
                                _tilesFailed
                                    ? 'Карта недоступна. Проверьте соединение.'
                                    : 'Нажмите на карте, чтобы выбрать место',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: Material(
                          color: Theme.of(context).colorScheme.surface,
                          child: InkWell(
                            onTap: () => launchUrl(
                              Uri.parse(_config!['attribution_url'] as String),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Text(
                                _config!['attribution'] as String,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_selected != null) ...[
                  TextField(
                    controller: _addressText,
                    maxLines: 2,
                    minLines: 1,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      labelText: 'Выбранный адрес',
                      counterText: '',
                      helperText: 'При необходимости уточните дом или корпус',
                    ),
                    onChanged: (_) => setState(() => _addressRevision++),
                  ),
                  const SizedBox(height: 12),
                ],
                FilledButton.icon(
                  onPressed:
                      _selected == null ||
                          _busy ||
                          _addressText.text.trim().isEmpty
                      ? null
                      : () => Navigator.pop(
                          context,
                          MapAddress(
                            address: _addressText.text.trim(),
                            point: _selected!,
                          ),
                        ),
                  icon: const Icon(LucideIcons.check, size: 18),
                  label: const AppText('Использовать этот адрес'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
