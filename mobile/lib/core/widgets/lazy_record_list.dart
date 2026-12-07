import 'package:material_ui/material_ui.dart';

/// Lazy rendering for endpoints that return a complete collection.
/// Server-paged collections use LazyLoadFooter for actual network requests.
class LazyRecordList extends StatelessWidget {
  const LazyRecordList({
    required this.itemCount,
    required this.itemBuilder,
    this.header = const [],
    this.footer = const [],
    this.padding,
    this.physics = const AlwaysScrollableScrollPhysics(),
    super.key,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final List<Widget> header;
  final List<Widget> footer;
  final EdgeInsetsGeometry? padding;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) => ListView.builder(
    padding: padding,
    physics: physics,
    itemCount: itemCount + 2,
    itemBuilder: (context, index) {
      if (index == 0) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: header,
        );
      }
      if (index == itemCount + 1) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: footer,
        );
      }
      return itemBuilder(context, index - 1);
    },
  );
}
