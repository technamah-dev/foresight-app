import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/services/privacy_policy_service.dart';

import '../../helpers/fake_dialog_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('foresight/privacy_policy');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const policy = 'https://example.com/foresight/privacy';
  late FakeDialogService dialog;

  setUp(() => dialog = FakeDialogService());
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('opens only the configured URL without app or account data', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    await PrivacyPolicyService(dialog: dialog, url: policy).open();
    expect(calls.single.method, 'open');
    expect(calls.single.arguments, policy);
    expect(dialog.messages, isEmpty);
  });

  test('unpublished or invalid destinations never reach the OS', () async {
    var opened = false;
    messenger.setMockMethodCallHandler(channel, (_) async => opened = true);
    for (final url in [
      '',
      '[TODO: URL]',
      'http://example.com',
      'https:///policy',
      'https://user:password@example.com',
      'https://bad host/policy',
      'file:///privacy',
    ]) {
      dialog.messages.clear();
      await PrivacyPolicyService(dialog: dialog, url: url).open();
      expect(dialog.messages, ['privacy.unavailable'], reason: url);
    }
    expect(opened, isFalse);
  });

  test('reports a missing handler, a refusal or an OS error', () async {
    final service = PrivacyPolicyService(dialog: dialog, url: policy);
    await service.open();
    messenger.setMockMethodCallHandler(channel, (_) async => false);
    await service.open();
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'failed'),
    );
    await service.open();
    expect(dialog.messages, List.filled(3, 'privacy.open_failed'));
  });
}
