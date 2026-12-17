import 'package:foresight/core/network/api_endpoints.dart';

import 'recording_api_client.dart';

/// Answers for a [RecordingApiClient]: an onboarded user (practice allowed,
/// disclosures accepted). Any other call fails the test.
Object? onboardedServer(ApiCall call) => switch ((call.method, call.path)) {
  ('POST', ApiEndpoints.eligibilityCheck) => <String, Object?>{
    'practiceAllowed': true,
    'realMoneyAllowed': false,
  },
  ('GET', ApiEndpoints.me) => <String, Object?>{
    'id': 'usr_test',
    'region': 'IN',
    'isPro': false,
    'disclosures': <String, Object?>{
      'currentVersion': 'v1',
      'acceptedVersion': 'v1',
    },
  },
  ('GET', ApiEndpoints.limits) => <String, Object?>{
    'sessionReminderMinutes': null,
    'reminderOptions': <Object?>[15, 30, 60],
  },
  _ => throw StateError('unexpected call: ${call.method} ${call.path}'),
};
