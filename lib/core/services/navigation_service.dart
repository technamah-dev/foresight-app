import 'package:get/get.dart';

/// Navigation for ViewModels, so they never touch `Get` or a `BuildContext`.
abstract interface class NavigationService {
  Future<Object?> toNamed(String route, {Object? arguments});

  Future<Object?> offAllNamed(String route, {Object? arguments});

  void back();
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
  Future<Object?> offAllNamed(String route, {Object? arguments}) =>
      Get.offAllNamed<Object?>(route, arguments: arguments) ??
      Future<Object?>.value();

  @override
  void back() => Get.back<Object?>();
}
