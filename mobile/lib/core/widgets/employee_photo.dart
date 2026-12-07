import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_repository.dart';
import '../storage/account_scope.dart';

final employeePhotoProvider = FutureProvider.autoDispose
    .family<Uint8List, String>((ref, path) async {
      ref.watch(accountScopeProvider);
      final response = await ref
          .watch(apiClientProvider)
          .dio
          .get<List<int>>(
            path,
            options: Options(responseType: ResponseType.bytes),
          );
      return Uint8List.fromList(response.data!);
    });

class EmployeePhoto extends ConsumerWidget {
  const EmployeePhoto({
    required this.url,
    required this.fallback,
    this.fit = BoxFit.cover,
    super.key,
  });
  final String? url;
  final Widget fallback;
  final BoxFit fit;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = url;
    if (path == null || path.isEmpty) return fallback;
    if (path.startsWith('/photos/') ||
        path.startsWith('/equipment-photos/') ||
        path.startsWith('/object-photos/')) {
      return ref
          .watch(employeePhotoProvider(path))
          .when(
            data: (bytes) => Image.memory(
              bytes,
              fit: fit,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, _, _) => fallback,
            ),
            error: (_, _) => fallback,
            loading: () => fallback,
          );
    }
    final uri = Uri.tryParse(path);
    if (uri == null || !['https', 'http'].contains(uri.scheme)) return fallback;
    return Image.network(
      path,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
