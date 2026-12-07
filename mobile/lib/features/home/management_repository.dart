import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/data/auth_repository.dart';
import '../../core/storage/account_scope.dart';

class ManagementPage {
  ManagementPage.fromJson(Map<String, dynamic> json)
    : items = (json['items'] as List).cast<Map<String, dynamic>>(),
      total = json['total'] as int,
      labels = Map<String, String>.from(json['labels'] as Map? ?? {}),
      sorts = (json['sorts'] as List? ?? ['date']).cast<String>(),
      statuses = (json['statuses'] as List? ?? []).cast<String>(),
      hasCity = json['has_city'] == true;
  final List<Map<String, dynamic>> items;
  final int total;
  final Map<String, String> labels;
  final List<String> sorts;
  final List<String> statuses;
  final bool hasCity;
}

final managementPageProvider = FutureProvider.autoDispose
    .family<ManagementPage, String>((ref, path) async {
      ref.watch(accountScopeProvider);
      final response = await ref
          .watch(apiClientProvider)
          .dio
          .get<Map<String, dynamic>>(path);
      return ManagementPage.fromJson(response.data!);
    }, retry: (_, _) => null);

final managementRecordProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, path) async {
      ref.watch(accountScopeProvider);
      final response = await ref
          .watch(apiClientProvider)
          .dio
          .get<Map<String, dynamic>>(path);
      return response.data!;
    });

final managementListProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, path) async {
      ref.watch(accountScopeProvider);
      final response = await ref
          .watch(apiClientProvider)
          .dio
          .get<List<dynamic>>(path);
      return response.data!.cast<Map<String, dynamic>>();
    });
