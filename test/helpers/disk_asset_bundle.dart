import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Reads assets straight from the project folder. `flutter test` runs with
/// the project root as the working directory, and the dev-only (flavoured)
/// fixtures are invisible to `rootBundle` in tests. A missing file throws a
/// [FlutterError], like `rootBundle`.
final class DiskAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final file = File(key);
    if (!file.existsSync()) {
      throw FlutterError('Unable to load asset: "$key".');
    }
    // Synchronous, so it also completes under a widget test's fake clock.
    return ByteData.sublistView(file.readAsBytesSync());
  }
}
