import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/auth_token_api.dart';
import 'package:foresight/data/datasources/remote/account_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/auth_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/config_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/eligibility_remote_data_source.dart';
import 'package:foresight/data/models/otp_challenge.dart';

import '../helpers/fake_http_adapter.dart';

void main() {
  test('all account requests and responses match Fastify examples', () async {
    final examples = jsonDecode(
      await File('test/contracts/accounts.json').readAsString(),
    ) as Map<String, Object?>;
    final dio = Dio()
      ..httpClientAdapter = FakeHttpAdapter((req) {
        final key = '${req.method} ${req.path}';
        final example = examples.remove(key)! as Map<String, Object?>;
        expect(req.data, example['body'], reason: key);
        return FakeHttpAdapter.json(
          example['status']! as int,
          example['response'],
        );
      });
    addTearDown(dio.close);
    final api = DioApiClient(dio);
    final config = await ConfigRemoteDataSource(api).load();
    expect(config.requiresUpdate(installed: '0.9.0'), isTrue);
    expect(config.requiresUpdate(installed: '1.0.0'), isFalse);
    final auth = AuthRemoteDataSource(api: api);
    const contact = OtpDestination.email('local@example.test');
    expect((await auth.requestOtp(contact)).resendAfter.inSeconds, 30);
    final login = await auth.verifyOtp(contact, '000000');
    expect(login.isNewUser, isTrue);
    final tokens = DioAuthTokenApi(dio);
    final refreshed = await tokens.refresh(login.tokens.refreshToken);
    expect(
      (await EligibilityRemoteDataSource(api).check()).realMoneyAllowed,
      isFalse,
    );
    final account = AccountRemoteDataSource(api);
    expect((await account.me()).disclosures.acceptedCurrent, isFalse);
    expect((await account.updateDisplayName('Example')).displayName, 'Example');
    expect((await account.acceptDisclosures('v1')).acceptedCurrent, isTrue);
    await account.requestDeletionCode();
    await account.deleteAccount('000000');
    for (final all in [true, false]) {
      await tokens.logout(
        refreshToken: refreshed.refreshToken,
        allDevices: all,
      );
    }
    expect(examples, isEmpty);
  });
}
