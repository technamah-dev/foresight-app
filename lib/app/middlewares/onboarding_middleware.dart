import 'package:flutter/widgets.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';

/// Age and risk disclosures not accepted for the current version: go to Age
/// and risk. Runs after AuthMiddleware, the only guard on that screen.
class OnboardingMiddleware extends GetMiddleware {
  OnboardingMiddleware({this._session, super.priority = 30});

  final SessionService? _session;

  SessionService get _reader => _session ?? Get.find<SessionService>();

  @override
  RouteSettings? redirect(String? route) {
    if (_reader.hasAcceptedCurrentDisclosures) return null;
    return const RouteSettings(name: Routes.ageRisk);
  }
}
