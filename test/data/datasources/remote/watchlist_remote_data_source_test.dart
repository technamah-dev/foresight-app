import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/data/datasources/remote/watchlist_remote_data_source.dart';

import '../../../helpers/recording_api_client.dart';

void main() {
  test('saved markets use only authenticated watchlist routes', () async {
    final api = RecordingApiClient(
      (_) => {
        'tickers': ['A', 'B'],
      },
    );
    final saved = WatchlistRemoteDataSource(api);
    await saved.add('A');
    expect(await saved.list(), ['A', 'B']);
    await saved.remove('A');
    expect(api.calls.map((c) => '${c.method} ${c.path}'), [
      'PUT /watchlist/A',
      'GET /watchlist',
      'DELETE /watchlist/A',
    ]);
    expect(api.calls.every((c) => c.authenticated), isTrue);
  });
  test('rejects a malformed path before making any request', () async {
    final api = RecordingApiClient();
    final saved = WatchlistRemoteDataSource(api);
    await expectLater(saved.add('../me'), throwsA(isA<ValidationException>()));
    await expectLater(saved.remove(''), throwsA(isA<ValidationException>()));
    expect(api.calls, isEmpty);
  });
  test('rejects duplicate or invalid saved markets', () async {
    for (final data in <Object?>[
      null,
      ['A', 'A'],
      ['bad'],
      [42],
    ]) {
      final saved = WatchlistRemoteDataSource(
        RecordingApiClient((_) => {'tickers': data}),
      );
      await expectLater(saved.list(), throwsFormatException);
    }
  });
}
