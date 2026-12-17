import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:foresight/core/security/screen_protection_service.dart';

/// Keeps screen protection on while this widget is mounted.
class ScreenProtected extends StatefulWidget {
  const ScreenProtected({
    required this.service,
    required this.child,
    super.key,
  });

  final ScreenProtectionService service;
  final Widget child;

  @override
  State<ScreenProtected> createState() => _ScreenProtectedState();
}

class _ScreenProtectedState extends State<ScreenProtected> {
  // The service that was acquired, so a rebuild with another service still
  // releases the right one.
  late ScreenProtectionService _held;

  @override
  void initState() {
    super.initState();
    _held = widget.service;
    unawaited(_held.acquire());
  }

  @override
  void didUpdateWidget(ScreenProtected oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.service, _held)) {
      unawaited(_held.release());
      _held = widget.service;
      unawaited(_held.acquire());
    }
  }

  @override
  void dispose() {
    unawaited(_held.release());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
