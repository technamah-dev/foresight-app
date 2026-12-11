import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/config/flavor.dart';

void main() {
  group('Flavor', () {
    test('names equal the native flavours passed with --flavor', () {
      expect(Flavor.values.map((f) => f.name), <String>[
        'dev',
        'staging',
        'prod',
      ]);
    });

    test('only prod is prod', () {
      expect(Flavor.prod.isProd, isTrue);
      expect(Flavor.staging.isProd, isFalse);
      expect(Flavor.dev.isProd, isFalse);
    });
  });
}
