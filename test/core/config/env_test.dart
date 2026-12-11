import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/flavor.dart';

void main() {
  group('Env.forFlavor', () {
    for (final flavor in Flavor.values) {
      group(flavor.name, () {
        final env = Env.forFlavor(flavor);

        test('round-trips the flavour', () {
          expect(env.flavor, flavor);
        });

        test('uses https for the API and wss for realtime', () {
          expect(env.apiBaseUrl.scheme, 'https');
          expect(env.wsUrl.scheme, 'wss');
        });

        test('versions both endpoints under /v1 on the same host', () {
          expect(env.apiBaseUrl.path, '/v1');
          expect(env.wsUrl.path, '/v1/ws');
          expect(env.wsUrl.host, env.apiBaseUrl.host);
        });

        test('carries no credentials, query or fragment', () {
          for (final uri in <Uri>[env.apiBaseUrl, env.wsUrl]) {
            expect(uri.userInfo, isEmpty);
            expect(uri.hasQuery, isFalse);
            expect(uri.hasFragment, isFalse);
          }
        });
      });
    }

    test('gives every flavour its own host', () {
      final hosts = Flavor.values
          .map((flavor) => Env.forFlavor(flavor).apiBaseUrl.host)
          .toSet();
      expect(hosts, hasLength(Flavor.values.length));
    });

    test('uses the placeholder hosts until the real ones are decided', () {
      expect(
        Env.forFlavor(Flavor.dev).apiBaseUrl,
        Uri.parse('https://api.dev.foresight.invalid/v1'),
      );
      expect(
        Env.forFlavor(Flavor.staging).apiBaseUrl,
        Uri.parse('https://api.staging.foresight.invalid/v1'),
      );
      expect(
        Env.forFlavor(Flavor.prod).apiBaseUrl,
        Uri.parse('https://api.foresight.invalid/v1'),
      );
    });

    test('mock data is for dev only', () {
      expect(Env.forFlavor(Flavor.dev).useMockData, isTrue);
      expect(Env.forFlavor(Flavor.staging).useMockData, isFalse);
      expect(Env.forFlavor(Flavor.prod).useMockData, isFalse);
    });
  });
}
