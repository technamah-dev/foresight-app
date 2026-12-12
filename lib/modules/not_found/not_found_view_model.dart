import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:get/get.dart';

class NotFoundViewModel extends GetxController {
  NotFoundViewModel({required this._navigation});

  final NavigationService _navigation;

  // Home ends up as the only page, so the route that led here is not
  // reachable with Back. When Home is already the page at the bottom of the
  // stack, the user goes back to it as it was; opening it again would close
  // its new view model (see NavigationService.offAllNamed). Otherwise Home
  // replaces the stack, and its guards decide where the user lands.
  void goHome() {
    if (_navigation.backToRoot() != Routes.home) {
      unawaited(_navigation.offAllNamed(Routes.home));
    }
  }
}
