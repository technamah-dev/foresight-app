import 'package:flutter/widgets.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:get/get.dart';

/// Flag off: show the not-found screen, so a hidden route looks like a route
/// that does not exist. Runs first, before the user's session is examined.
// TODO(sprint-6): attach to the Phase 2 routes with Feature.realMoneyTrading.
class FeatureFlagMiddleware extends GetMiddleware {
  FeatureFlagMiddleware(this.feature, {this._flags, super.priority = 10});

  final Feature feature;
  final FeatureFlagService? _flags;

  FeatureFlagService get _reader => _flags ?? Get.find<FeatureFlagService>();

  @override
  RouteSettings? redirect(String? route) {
    if (_reader.isEnabled(feature)) return null;
    return const RouteSettings(name: Routes.notFound);
  }
}
