import 'package:flutter/widgets.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';

/// Not eligible for real-money trading: go to Home, a practice-only route.
/// The server decides eligibility; this only mirrors its last answer.
// TODO(sprint-6): attach to the Phase 2 routes, after FeatureFlagMiddleware.
class EligibilityMiddleware extends GetMiddleware {
  EligibilityMiddleware({this._session, super.priority = 40});

  final SessionService? _session;

  SessionService get _reader => _session ?? Get.find<SessionService>();

  @override
  RouteSettings? redirect(String? route) {
    if (_reader.isRealMoneyEligible) return null;
    return const RouteSettings(name: Routes.home);
  }
}
