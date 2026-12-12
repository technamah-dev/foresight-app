import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/flavor.dart';

/// Each flavour's Android application id, read from the Gradle file.
Map<String, String> _androidApplicationIds() {
  final gradle = File('android/app/build.gradle.kts').readAsStringSync();
  final base = RegExp('applicationId = "([^"]+)"').firstMatch(gradle)![1]!;
  final suffix = RegExp('applicationIdSuffix = "([^"]*)"');
  return <String, String>{
    for (final flavor in RegExp(
      r'create\("(\w+)"\)\s*\{([^}]*)\}',
    ).allMatches(gradle))
      flavor[1]!: base + (suffix.firstMatch(flavor[2]!)?[1] ?? ''),
  };
}

void main() {
  group('Env.forFlavor', () {
    final applicationIds = _androidApplicationIds();
    final xcodeProject = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();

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

        test('turns App Check on', () {
          expect(env.appCheck.enabled, isTrue);
        });

        test("RASP knows the flavour's Android and iOS app ids", () {
          final id = applicationIds[flavor.name];

          expect(id, isNotNull);
          expect(env.rasp.androidPackageName, id);
          expect(env.rasp.iosBundleIds, <String>[id!]);
          expect(xcodeProject, contains('PRODUCT_BUNDLE_IDENTIFIER = $id;'));
        });

        test('RASP stays notConfigured until the owner provides its '
            'settings (TODO(owner) in env.dart, open question Q1)', () {
          expect(env.rasp.watcherMail, isNull);
          expect(env.rasp.androidCertificateHashes, isEmpty);
          expect(env.rasp.iosTeamId, isNull);
          for (final platform in TargetPlatform.values) {
            expect(env.rasp.isConfiguredFor(platform), isFalse);
          }
        });

        test('locks the app after 5 minutes in the background', () {
          expect(env.appLockTimeout, const Duration(minutes: 5));
        });

        test('has no RevenueCat key unless the build is given one', () {
          expect(env.revenueCatAndroidKey, isEmpty);
        });
      });
    }

    test('every flavour uses the staging backend for now (owner)', () {
      for (final flavor in Flavor.values) {
        final env = Env.forFlavor(flavor);

        expect(
          env.apiBaseUrl,
          Uri.parse(
            'https://foresight-bff-775369890866.us-central1.run.app/v1',
          ),
        );
        expect(
          env.wsUrl,
          Uri.parse(
            'wss://foresight-bff-775369890866.us-central1.run.app/v1/ws',
          ),
        );
      }
    });

    test('the realtime endpoint is on the API host, over TLS', () {
      for (final flavor in Flavor.values) {
        final env = Env.forFlavor(flavor);

        expect(env.apiBaseUrl.scheme, 'https');
        expect(env.wsUrl.scheme, 'wss');
        expect(env.wsUrl.host, env.apiBaseUrl.host);
      }
    });

    test('mock data is for dev only', () {
      expect(Env.forFlavor(Flavor.dev).useMockData, isTrue);
      expect(Env.forFlavor(Flavor.staging).useMockData, isFalse);
      expect(Env.forFlavor(Flavor.prod).useMockData, isFalse);
    });

    test('dev is unpinned: its mock data never reaches a server', () {
      final pinning = Env.forFlavor(Flavor.dev).pinning;

      expect(pinning.hosts, isEmpty);
      expect(pinning.isEnforced, isFalse);
    });

    test('staging and prod pin exactly their own API host, so a new host '
        'cannot ship without its pins', () {
      for (final flavor in <Flavor>[Flavor.staging, Flavor.prod]) {
        final env = Env.forFlavor(flavor);

        expect(env.pinning.hosts, <String>{env.apiBaseUrl.host});
      }
    });

    test('staging and prod pins are not enforced: Google rotates the '
        'Cloud Run key (TODO(sprint-7) in env.dart)', () {
      for (final flavor in <Flavor>[Flavor.staging, Flavor.prod]) {
        final pinning = Env.forFlavor(flavor).pinning;

        expect(pinning.pins, isEmpty);
        expect(pinning.isEnforced, isFalse);
      }
    });
  });
}
