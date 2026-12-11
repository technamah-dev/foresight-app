import 'package:flutter/widgets.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';

/// Not entitled to Pro: go to the Pro paywall.
class ProMiddleware extends GetMiddleware {
  ProMiddleware({this._session, super.priority = 50});

  final SessionService? _session;

  SessionService get _reader => _session ?? Get.find<SessionService>();

  @override
  RouteSettings? redirect(String? route) {
    if (_reader.isPro) return null;
    return const RouteSettings(name: Routes.pro);
  }
}
