import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Hides the app's content in the iOS app switcher, where FLAG_SECURE does not
/// exist. Shows an opaque cover while the app is inactive, hidden or paused.
class PrivacyCover extends StatefulWidget {
  const PrivacyCover({required this.child, this.enabled, super.key});

  final Widget child;

  /// Defaults to true on iOS only.
  final bool? enabled;

  @override
  State<PrivacyCover> createState() => _PrivacyCoverState();
}

class _PrivacyCoverState extends State<PrivacyCover> {
  AppLifecycleListener? _listener;
  bool _covered = false;

  bool get _enabled =>
      widget.enabled ?? defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PrivacyCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _listener?.dispose();
    super.dispose();
  }

  void _sync() {
    if (_enabled) {
      _listener ??= AppLifecycleListener(onStateChange: _onStateChange);
    } else {
      _listener?.dispose();
      _listener = null;
      _covered = false;
    }
  }

  void _onStateChange(AppLifecycleState state) {
    final covered = switch (state) {
      AppLifecycleState.inactive ||
      AppLifecycleState.hidden ||
      AppLifecycleState.paused => true,
      AppLifecycleState.resumed => false,
      AppLifecycleState.detached => _covered,
    };
    if (covered != _covered && mounted) setState(() => _covered = covered);
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return widget.child;
    final colors = Theme.of(context).colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_covered)
          Positioned.fill(
            child: Material(
              color: colors.surface,
              child: Center(
                child: Text(
                  'app.name'.tr,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
