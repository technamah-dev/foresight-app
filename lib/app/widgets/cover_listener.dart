import 'package:flutter/widgets.dart';
import 'package:foresight/core/services/route_visibility.dart';

/// Calls [onCovered] when another page is pushed over this one, and
/// [onUncovered] when that page goes and this one shows again. A dialog,
/// bottom sheet or snackbar calls neither. Outside a page route, and on a
/// navigator without [observer], it does nothing.
class CoverListener extends StatefulWidget {
  CoverListener({
    required this.onCovered,
    required this.onUncovered,
    required this.child,
    RouteObserver<PageRoute<dynamic>>? observer,
    super.key,
  }) : observer = observer ?? RouteVisibility.pages;

  final VoidCallback onCovered;
  final VoidCallback onUncovered;
  final Widget child;
  final RouteObserver<PageRoute<dynamic>> observer;

  @override
  State<CoverListener> createState() => _CoverListenerState();
}

class _CoverListenerState extends State<CoverListener> with RouteAware {
  PageRoute<dynamic>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _route) return;
    widget.observer.unsubscribe(this);
    _route = route is PageRoute<dynamic> ? route : null;
    if (_route case final route?) widget.observer.subscribe(this, route);
  }

  @override
  void didPushNext() => widget.onCovered();

  @override
  void didPopNext() => widget.onUncovered();

  @override
  void dispose() {
    widget.observer.unsubscribe(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
