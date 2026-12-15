import 'package:flutter/widgets.dart';

/// Fixed content above and below a variable number of rows. One scrollable
/// keeps the headers, rows and footer in the same accessibility order.
class SectionList extends StatelessWidget {
  const SectionList({
    required this.header,
    required this.itemCount,
    required this.itemBuilder,
    required this.padding,
    this.footer = const <Widget>[],
    this.physics,
    super.key,
  });

  final List<Widget> header;
  final List<Widget> footer;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final EdgeInsets padding;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) => ListView.builder(
    padding: padding,
    physics: physics,
    itemCount: header.length + itemCount + footer.length,
    itemBuilder: (context, index) {
      if (index < header.length) return header[index];
      final row = index - header.length;
      if (row < itemCount) return itemBuilder(context, row);
      return footer[row - itemCount];
    },
  );
}
