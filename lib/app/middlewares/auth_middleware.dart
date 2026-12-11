import 'package:flutter/widgets.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';

/// No valid session: go to Welcome.
class AuthMiddleware extends GetMiddleware {
  AuthMiddleware({this._session, super.priority = 20});

  final SessionService? _session;

  // Resolved at redirect time: the page table is built before InitialBinding
  // has registered the service.
  SessionService get _reader => _session ?? Get.find<SessionService>();

  @override
  RouteSettings? redirect(String? route) {
    if (_reader.isAuthenticated) return null;
    return const RouteSettings(name: Routes.welcome);
  }
}
