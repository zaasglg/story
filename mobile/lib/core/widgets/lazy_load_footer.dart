import 'package:material_ui/material_ui.dart';

import '../localization/localized_widgets.dart';
import '../../app/design_tokens.dart';

/// Place last in a lazy list. Building it near the viewport requests one page.
class LazyLoadFooter extends StatefulWidget {
  const LazyLoadFooter({
    required this.loading,
    required this.hasMore,
    required this.failed,
    required this.onLoadMore,
    required this.onRetry,
    super.key,
  });
  final bool loading;
  final bool hasMore;
  final bool failed;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;

  @override
  State<LazyLoadFooter> createState() => _LazyLoadFooterState();
}

class _LazyLoadFooterState extends State<LazyLoadFooter> {
  bool _scheduled = false;

  void _schedule() {
    if (_scheduled || widget.loading || widget.failed || !widget.hasMore) {
      return;
    }
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted && !widget.loading && !widget.failed && widget.hasMore) {
        widget.onLoadMore();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _schedule();
    if (widget.failed) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: TextButton(
          onPressed: widget.onRetry,
          child: const AppText('Не удалось загрузить ещё. Повторить'),
        ),
      );
    }
    if (widget.loading || widget.hasMore) {
      return Semantics(
        label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              LinearProgressIndicator(
                minHeight: AppSpacing.xs,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      );
    }
    return const SizedBox(height: 12);
  }
}

String lazyPagePath(String firstPagePath, int page, {int pageSize = 25}) {
  final uri = Uri.parse(firstPagePath);
  return uri
      .replace(
        queryParameters: {
          ...uri.queryParameters,
          'limit': '$pageSize',
          'offset': '${page * pageSize}',
        },
      )
      .toString();
}

/// Stable server IDs prevent repeated records at page boundaries.
List<Map<String, dynamic>> mergeLazyRecords(
  Iterable<List<Map<String, dynamic>>> pages,
) {
  final result = <Map<String, dynamic>>[];
  final positions = <Object, int>{};
  for (final page in pages) {
    for (final row in page) {
      final key =
          row['id'] ??
          (row['worker_user_id'] == null
              ? null
              : '${row['worker_user_id']}:${row['work_date']}:${row['object_id']}');
      if (key != null && positions.containsKey(key)) {
        result[positions[key]!] = row;
      } else {
        if (key != null) positions[key] = result.length;
        result.add(row);
      }
    }
  }
  return result;
}
