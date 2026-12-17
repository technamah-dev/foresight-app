import 'package:flutter/widgets.dart';
import 'package:foresight/core/security/screen_protected.dart';
import 'package:foresight/core/security/screen_protection_service.dart';
import 'package:get/get.dart';

/// Blocks screenshots and screen recording while the page is on screen
/// (build spec section 9: trade confirm, personal data, account deletion).
/// It never redirects.
class ScreenProtectionMiddleware extends GetMiddleware {
  ScreenProtectionMiddleware({this._service, super.priority = 0});

  final ScreenProtectionService? _service;

  // Resolved when the page is built: the page table is built before
  // InitialBinding has registered the service.
  ScreenProtectionService get _resolved =>
      _service ?? Get.find<ScreenProtectionService>();

  @override
  Widget onPageBuilt(Widget page) =>
      ScreenProtected(service: _resolved, child: page);
}
