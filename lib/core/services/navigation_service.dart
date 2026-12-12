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
}

final class GetNavigationService implements NavigationService {
  const GetNavigationService();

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

  @override
  void back() => Get.back<Object?>();

  @override
  String backToRoot() {
    Get.until((route) => route.isFirst);
    return Get.currentRoute;
  }
}
