import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/datasources/mock/mock_library.dart';
import 'package:foresight/data/datasources/remote/notices_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/watchlist_remote_data_source.dart';
import 'package:foresight/data/models/market_notice.dart';
import 'package:foresight/data/repositories/impl/library_repository_impl.dart';

import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_api_client.dart';

void main() {
  test('saved markets, history and read receipts stay authenticated', () async {
    final api = RecordingApiClient(
      (call) => switch (call.path) {
        '/watchlist' => {
          'tickers': ['SAMPLE'],
        },
        '/notifications' => {
          'pushPaused': false,
          'items': [
            {
              'id': 'n1',
              'ticker': 'SAMPLE',
              'type': 'result',
              'read': false,
              'createdAt': '2026-12-16T00:00:00Z',
            },
          ],
        },
        _ => null,
      },
    );
    final repository = LibraryRepositoryImpl(
      WatchlistRemoteDataSource(api),
      NoticesRemoteDataSource(api),
    );
    await repository.setSaved('SAMPLE', saved: true);
    expect(((await repository.saved()) as Ok<List<String>>).value, ['SAMPLE']);
    await repository.setSaved('SAMPLE', saved: false);
    final notice =
        ((await repository.notices()) as Ok<NoticeFeed>).value.items.single;
    expect(notice.read, isFalse);
    expect(notice.asRead().read, isTrue);
    await repository.markRead(notice.event.id);
    expect(api.calls.map((c) => '${c.method} ${c.path}'), [
      'PUT /watchlist/SAMPLE',
      'GET /watchlist',
      'DELETE /watchlist/SAMPLE',
      'GET /notifications',
      'PUT /notifications/n1/read',
    ]);
    expect(api.calls.every((c) => c.authenticated), isTrue);
    expect(
      (await repository.markRead('../me') as Err<void>).failure,
      isA<ValidationFailure>(),
    );
    for (final ids in [
      <String>[],
      ['../me'],
      List.filled(101, 'n1'),
    ]) {
      expect(await repository.markBatch(ids), isA<Err<void>>());
    }
    expect(api.calls, hasLength(5));
    await repository.markBatch(['n1']);
    expect(api.calls.last.path, '/notifications/read');
    expect(api.calls.last.body, {
      'ids': ['n1'],
    });
    await repository.setPushPaused(paused: true);
    expect(api.calls.last.path, '/notifications/push');
    expect(api.calls.last.body, {'paused': true});
    expect(api.calls.every((c) => c.authenticated), isTrue);
  });
  test('malformed notification data fails closed', () async {
    final api = RecordingApiClient(
      (_) => {
        'items': [
          {'read': false},
        ],
      },
    );
    final repository = LibraryRepositoryImpl(
      WatchlistRemoteDataSource(api),
      NoticesRemoteDataSource(api),
    );
    expect(await repository.notices(), isA<Err<NoticeFeed>>());
  });
  test('demo watchlist and read history reset on session changes', () async {
    final session = FakeSessionManager();
    addTearDown(session.close);
    final repo = MockLibrary(session);
    await repo.setSaved('A', saved: true);
    await repo.markRead('demo1');
    expect(
      ((await repo.notices()) as Ok<NoticeFeed>).value.items.first.read,
      isTrue,
    );
    await repo.setPushPaused(paused: true);
    expect(((await repo.notices()) as Ok<NoticeFeed>).value.pushPaused, isTrue);
    session.sessionGeneration++;
    expect(
      ((await repo.notices()) as Ok<NoticeFeed>).value.pushPaused,
      isFalse,
    );
    expect(
      ((await repo.notices()) as Ok<NoticeFeed>).value.items.first.read,
      isFalse,
    );
    expect(((await repo.saved()) as Ok<List<String>>).value, isEmpty);
  });
}
