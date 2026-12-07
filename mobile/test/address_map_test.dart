import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:m1917/features/maps/address_map_screen.dart';

class _MapAdapter implements HttpClientAdapter {
  RequestOptions? last;
  int status = 200;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    return ResponseBody.fromString(
      jsonEncode([
        {
          'address': 'Липецк, Строителей, 10',
          'latitude': 52.6,
          'longitude': 39.6,
        },
      ]),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test(
    'search decodes address and coordinates and sends query separately',
    () async {
      final adapter = _MapAdapter();
      final dio = Dio()..httpClientAdapter = adapter;
      final result = await AddressMapRepository(dio).search('Липецк & дом 10');
      expect(adapter.last!.queryParameters['q'], 'Липецк & дом 10');
      expect(result.single.address, 'Липецк, Строителей, 10');
      expect(result.single.point, const LatLng(52.6, 39.6));
      dio.close();
    },
  );
  test('reverse sends selected point and propagates service failure', () async {
    final adapter = _MapAdapter();
    final dio = Dio()..httpClientAdapter = adapter;
    final repository = AddressMapRepository(dio);
    await repository.reverse(const LatLng(52.6123, 39.6456));
    expect(adapter.last!.queryParameters, {
      'latitude': 52.6123,
      'longitude': 39.6456,
    });
    adapter.status = 503;
    await expectLater(
      repository.search('Липецк'),
      throwsA(isA<DioException>()),
    );
    dio.close();
  });
}
