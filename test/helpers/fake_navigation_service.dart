import 'package:foresight/core/services/navigation_service.dart';

typedef NavigationCall = ({String method, String? route, Object? arguments});

/// Records calls instead of navigating, so ViewModel tests need no widgets.
class FakeNavigationService implements NavigationService {
  final List<NavigationCall> calls = <NavigationCall>[];

  /// Completes the futures returned by [toNamed] and [offAllNamed].
  Object? result;

  @override
  Future<Object?> toNamed(String route, {Object? arguments}) =>
      _record('toNamed', route, arguments);

  @override
  Future<Object?> offNamed(String route, {Object? arguments}) =>
      _record('offNamed', route, arguments);

  @override
  Future<Object?> offAllNamed(String route, {Object? arguments}) =>
      _record('offAllNamed', route, arguments);

  @override
  void back() => calls.add((method: 'back', route: null, arguments: null));

  /// What [backToRoot] returns: the route of the page at the bottom of the
  /// stack.
  String root = '/launch';

  @override
  String backToRoot() {
    calls.add((method: 'backToRoot', route: null, arguments: null));
    return root;
  }

  /// The routes [backTo] finds open.
  final List<String> openRoutes = <String>[];

  @override
  bool backTo(String route) {
    calls.add((method: 'backTo', route: route, arguments: null));
    return openRoutes.contains(route);
  }

  Future<Object?> _record(String method, String route, Object? arguments) {
    calls.add((method: method, route: route, arguments: arguments));
    return Future<Object?>.value(result);
  }
}
