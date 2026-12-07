import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:m1917/core/widgets/lazy_load_footer.dart';

void main() {
  test('page paths retain filters and merging replaces duplicate IDs', () {
    final path = Uri.parse(
      lazyPagePath('/records?q=Асан&city_id=one&limit=25&offset=0', 2),
    );
    expect(path.queryParameters['q'], 'Асан');
    expect(path.queryParameters['city_id'], 'one');
    expect(path.queryParameters['offset'], '50');
    final rows = mergeLazyRecords([
      [
        {'id': 'one', 'name': 'old'},
        {'id': 'two'},
      ],
      [
        {'id': 'one', 'name': 'updated'},
        {'id': 'three'},
      ],
    ]);
    expect(rows.map((row) => row['id']), ['one', 'two', 'three']);
    expect(rows.first['name'], 'updated');
  });

  testWidgets('footer requests data only when lazy scrolling reaches it', (
    tester,
  ) async {
    var requests = 0;
    var loading = false;
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return ListView.builder(
                itemCount: 41,
                itemBuilder: (_, index) => index < 40
                    ? const SizedBox(height: 80)
                    : LazyLoadFooter(
                        loading: loading,
                        hasMore: true,
                        failed: false,
                        onLoadMore: () {
                          requests++;
                          update(() => loading = true);
                        },
                        onRetry: () {},
                      ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(requests, 0);
    await tester.drag(find.byType(ListView), const Offset(0, -4000));
    await tester.pump();
    await tester.pump();
    expect(requests, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(requests, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('short lists fill the viewport and completed lists stop', (
    tester,
  ) async {
    var requests = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LazyLoadFooter(
            loading: false,
            hasMore: true,
            failed: false,
            onLoadMore: () => requests++,
            onRetry: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(requests, 1);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LazyLoadFooter(
            loading: false,
            hasMore: false,
            failed: false,
            onLoadMore: () => requests++,
            onRetry: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests, 1);
  });
}
