import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';

import '../../../helpers/disk_asset_bundle.dart';

/// Serves fixed text per asset key.
final class _MemoryBundle extends CachingAssetBundle {
  _MemoryBundle(this.files);

  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    final text = files[key];
    if (text == null) throw FlutterError('Unable to load asset: "$key".');
    return ByteData.sublistView(utf8.encode(text));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final loader = FixtureLoader(bundle: DiskAssetBundle());

  test('loads and decodes a fixture from assets/mocks', () async {
    final json = await loader.loadJson('config/config.json');

    expect(json, isA<Map<String, Object?>>());
    expect((json! as Map<String, Object?>)['featureFlags'], <String, Object?>{
      'realMoneyTrading': false,
    });
  });

  test('every call returns a fresh object', () async {
    final first = await loader.loadJson('auth/refresh.json');
    (first! as Map<String, Object?>)['accessToken'] = 'changed';

    final second = await loader.loadJson('auth/refresh.json');

    expect(
      (second! as Map<String, Object?>)['accessToken'],
      'mock-access-token-2',
    );
  });

  test('a missing fixture throws FlutterError', () async {
    await expectLater(
      loader.loadJson('markets/detail/SAMPLE-NOPE.json'),
      throwsA(isA<FlutterError>()),
    );
  });

  test('malformed JSON throws FormatException', () async {
    final broken = FixtureLoader(
      bundle: _MemoryBundle(<String, String>{
        'assets/mocks/broken.json': '{"markets": [',
      }),
    );

    await expectLater(
      broken.loadJson('broken.json'),
      throwsA(isA<FormatException>()),
    );
  });

  test('paths outside assets/mocks are refused', () async {
    for (final path in <String>[
      '',
      '/etc/hosts',
      '../pubspec.yaml',
      'auth/../../pubspec.yaml',
      r'auth\otp_verify.json',
    ]) {
      await expectLater(
        loader.loadJson(path),
        throwsArgumentError,
        reason: path,
      );
    }
  });

  test('reads through rootBundle by default', () async {
    // Flavoured assets are invisible to plain `flutter test`, so answer the
    // asset channel that rootBundle uses.
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMessageHandler('flutter/assets', (message) async {
            final key = utf8.decode(message!.buffer.asUint8List());
            if (key != 'assets/mocks/config/config.json') return null;
            return ByteData.sublistView(utf8.encode('{"from": "rootBundle"}'));
          });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));

    expect(await FixtureLoader().loadJson('config/config.json'), {
      'from': 'rootBundle',
    });
  });

  test('the root folder', () {
    expect(FixtureLoader.root, 'assets/mocks');
  });
}
