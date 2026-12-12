import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

/// Navigation for ViewModels, so they never touch `Get` or a `BuildContext`.
abstract interface class NavigationService {
  Future<Object?> toNamed(String route, {Object? arguments});

  /// Replaces the current page with [route], e.g. the trade sheet with the
  /// order result.
  Future<Object?> offNamed(String route, {Object? arguments});

  /// Replaces the whole stack with [route]. Never use it for a page that is
  /// already in the stack: get 4.7.3 then closes the new page's view model
  /// (the old route's cleanup deletes the new instance), so the new page
  /// stops working. Go back to that page with [backToRoot] instead.
  Future<Object?> offAllNamed(String route, {Object? arguments});

  void back();

  /// Pops every page above the one at the bottom of the stack, and returns
  /// that page's route name.
  String backToRoot();

  /// Goes back to the topmost page named [route], closing the pages above
  /// it, and returns true. Returns false, changing nothing, when no page on
  /// the stack has that name. Check it before opening a page that may be
  /// open already: two pages of one view model type on a stack share one
  /// view model, and the second page's cleanup closes it.
  bool backTo(String route);
}

final class GetNavigationService implements NavigationService {
  /// `stack` watches the navigator; the app's [RouteStack.app] by default.
  const GetNavigationService([this._stack]);

  final RouteStack? _stack;

  RouteStack get _routes => _stack ?? RouteStack.app;

  // The type argument stays `Object?`: GetX builds `GetPageRoute<dynamic>` for
  // named routes, so a narrower type throws at runtime. GetX returns null
  // instead of a future when it skips a duplicate of the current route.
  @override
  Future<Object?> toNamed(String route, {Object? arguments}) =>
      Get.toNamed<Object?>(route, arguments: arguments) ??
      Future<Object?>.value();

  @override
  Future<Object?> offNamed(String route, {Object? arguments}) =>
      Get.offNamed<Object?>(route, arguments: arguments) ??
      Future<Object?>.value();

  @override
  Future<Object?> offAllNamed(String route, {Object? arguments}) =>
      Get.offAllNamed<Object?>(route, arguments: arguments) ??
      Future<Object?>.value();

  /// Pops the navigator itself: `Get.back` closes an open message instead
  /// and leaves the page open, so "You have Pro." would keep the paywall up.
  @override
  void back() {
    final navigator = Get.key.currentState;
    if (navigator != null && navigator.canPop()) navigator.pop();
  }

  @override
  String backToRoot() {
    Get.until((route) => route.isFirst);
    return Get.currentRoute;
  }

  @override
  bool backTo(String route) {
    if (!_routes.contains(route)) return false;
    Get.until((candidate) => candidate.settings.name == route);
    return true;
  }
}

/// The pages on a navigator, bottom first, so [NavigationService.backTo] can
/// tell whether a page is open. GetX keeps no such list. `ForesightApp`
/// registers [app] with its navigator.
final class RouteStack extends NavigatorObserver {
  /// The app's navigator.
  static final RouteStack app = RouteStack();

  final List<Route<dynamic>> _routes = <Route<dynamic>>[];

  /// The pages' route names, bottom first.
  List<String?> get names => <String?>[
    for (final route in _routes) route.settings.name,
  ];

  bool contains(String name) =>
      _routes.any((route) => route.settings.name == name);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // A navigator's first page: a new navigator, such as the next test's.
    if (previousRoute == null) _routes.clear();
    _routes.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _routes.remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _routes.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (newRoute == null) {
      if (index >= 0) _routes.removeAt(index);
    } else if (index >= 0) {
      _routes[index] = newRoute;
    } else {
      _routes.add(newRoute);
    }
  }
}
