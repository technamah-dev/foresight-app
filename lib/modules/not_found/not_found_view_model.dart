import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:get/get.dart';

class NotFoundViewModel extends GetxController {
  NotFoundViewModel({required this._navigation});

  final NavigationService _navigation;

  // Replaces the whole stack: the route that led here must not be reachable
  // with Back. The guards on Home still decide where the user lands.
  void goHome() => unawaited(_navigation.offAllNamed(Routes.home));
}
