import 'package:flutter/services.dart';
import 'package:foresight/core/services/dialog_service.dart';

/// One build-time policy destination for both entry points. Never accept
/// a URL from an API response, notification, route or text field.
final class PrivacyPolicyService {
  const PrivacyPolicyService({
    required this._dialog,
    this._url = const String.fromEnvironment(
      'PRIVACY_POLICY_URL',
      defaultValue: '[TODO: URL]', // S7-4, pending owner and counsel.
    ),
  });

  static const _channel = MethodChannel('foresight/privacy_policy');
  final DialogService _dialog;
  final String _url;

  Future<void> open() async {
    final uri = Uri.tryParse(_url);
    if (uri == null ||
        !uri.isScheme('https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        _url.contains(RegExp(r'\s'))) {
      _dialog.showMessage('privacy.unavailable');
      return;
    }
    try {
      if (await _channel.invokeMethod<bool>('open', uri.toString()) == true) {
        return;
      }
    } on PlatformException {
      // The OS could not start a browser.
    } on MissingPluginException {
      // This platform has no policy handler.
    }
    _dialog.showMessage('privacy.open_failed');
  }
}
