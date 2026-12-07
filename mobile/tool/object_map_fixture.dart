import 'dart:io';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/features/home/boss_objects_screen.dart';

const objectMapObjects = <Map<String, dynamic>>[
  {
    'id': 'business',
    'name': 'Бизнес-центр Центральный',
    'city_id': 'voronezh',
    'city_name': 'Воронеж',
    'address': 'Индустриальная, 25',
    'latitude': 51.672,
    'longitude': 39.184,
    'status': 'ACTIVE',
    'photo_url': '/object-photos/business',
    'photo_is_demo': true,
  },
  {
    'id': 'residential',
    'name': 'ЖК Северный',
    'city_id': 'lipetsk',
    'city_name': 'Липецк',
    'address': 'Строителей, 10',
    'latitude': 52.609,
    'longitude': 39.599,
    'status': 'ACTIVE',
    'photo_url': '/object-photos/residential',
    'photo_is_demo': true,
  },
  {
    'id': 'warehouse',
    'name': 'Склад Восточный',
    'city_id': 'kursk',
    'city_name': 'Курск',
    'address': 'Ленина, 30',
    'latitude': 51.730,
    'longitude': 36.193,
    'status': 'PLANNED',
    'photo_url': '/object-photos/warehouse',
    'photo_is_demo': true,
  },
];
const objectMapPoints = {
  'business': LatLng(51.672, 39.184),
  'residential': LatLng(52.609, 39.599),
  'warehouse': LatLng(51.730, 36.193),
};
const objectMapConfig = {
  'tile_url': 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  'attribution': '© OpenStreetMap',
  'attribution_url': 'https://www.openstreetmap.org/copyright',
};
final objectMapFixture = ObjectCityMapData(objectMapConfig, objectMapPoints);

class FixtureMapTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final path = File(
      'design/object_map/tiles/${coordinates.z}_${coordinates.x}_${coordinates.y}.png',
    );
    if (path.existsSync()) return MemoryImage(path.readAsBytesSync());
    return MemoryImage(
      File('design/object_map/tiles/blank.png').readAsBytesSync(),
    );
  }
}
