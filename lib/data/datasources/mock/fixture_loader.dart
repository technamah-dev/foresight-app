import 'dart:convert';

import 'package:flutter/services.dart';

/// Reads the JSON fixtures under `assets/mocks/`, which ship in the dev
/// flavour only.
final class FixtureLoader {
  FixtureLoader({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  /// Folder of every fixture, relative to the project root.
  static const root = 'assets/mocks';

  /// Decoded JSON of `assets/mocks/<relativePath>`. Throws FlutterError when
  /// missing, FormatException when not JSON, ArgumentError for a path that
  /// is empty, absolute or leaves `assets/mocks`.
  Future<Object?> loadJson(String relativePath) async {
    if (relativePath.isEmpty ||
        relativePath.startsWith('/') ||
        relativePath.contains(r'\') ||
        relativePath.split('/').contains('..')) {
      throw ArgumentError.value(relativePath, 'relativePath');
    }
    // Not cached: every call returns a fresh object the caller may change.
    final data = await _bundle.load('$root/$relativePath');
    final text = utf8.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    return jsonDecode(text);
  }
}
