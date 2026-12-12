import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/data/datasources/remote/markets_remote_data_source.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/data/models/price.dart';

import '../../../helpers/recording_api_client.dart';

Map<String, Object?> _market(String ticker) => <String, Object?>{
  'ticker': ticker,
  'eventTicker': 'KX',
  'seriesTicker': 'KXS',
  'title': 'Title',
  'category': 'crypto',
  'status': 'open',
};

Map<String, Object?> _series(String ticker, String range) => <String, Object?>{
  'ticker': ticker,
  'range': range,
  'periodMinutes': 60,
  'candles': <Object?>[
    <String, Object?>{'ts': 0, 'priceClose': '0.5'},
  ],
};

void main() {
  late RecordingApiClient api;
  late MarketsRemoteDataSource source;

  setUp(() {
    api = RecordingApiClient();
    source = MarketsRemoteDataSource(api);
  });

  test('lists one page with the query and the cursor', () async {
    api.respond = (_) => <String, Object?>{
      'markets': <Object?>[_market('KX-1')],
      'nextCursor': 'next',
    };

    final page = await source.list(
      MarketQuery(category: MarketCategory.crypto, search: 'btc'),
      cursor: 'abc',
    );

    expect(api.calls.single.method, 'GET');
    expect(api.calls.single.path, ApiEndpoints.markets);
    expect(api.calls.single.query, <String, Object?>{
      'category': 'crypto',
      'q': 'btc',
      'limit': 20,
      'cursor': 'abc',
    });
    expect(page.markets.single.ticker, 'KX-1');
    expect(page.nextCursor, 'next');
  });

  test('reads one market', () async {
    api.respond = (_) => _market('KX-1');

    final detail = await source.detail('KX-1');

    expect(api.calls.single.method, 'GET');
    expect(api.calls.single.path, ApiEndpoints.market('KX-1'));
    expect(detail.market.ticker, 'KX-1');
  });

  test('reads the candles of a range', () async {
    api.respond = (_) => _series('KX-1', '1W');

    final series = await source.candles('KX-1', CandleRange.week);

    expect(api.calls.single.path, ApiEndpoints.candles('KX-1'));
    expect(api.calls.single.query, <String, Object?>{'range': '1W'});
    expect(series.points.single.chance, Price(5000));
  });

  test('reads the orderbook of a market', () async {
    api.respond = (_) => <String, Object?>{
      'ticker': 'KX-1',
      'yesBids': <Object?>[
        <String, Object?>{'price': '0.41', 'quantity': '10.00'},
      ],
      'noBids': <Object?>[],
      'impliedYesAsk': null,
      'impliedNoAsk': '0.59',
    };

    final orderbook = await source.orderbook('KX-1');

    expect(api.calls.single.method, 'GET');
    expect(api.calls.single.path, ApiEndpoints.orderbook('KX-1'));
    expect(orderbook.askFor(MarketSide.no), Price(5900));
    expect(orderbook.askFor(MarketSide.yes), isNull);

    api.respond = (_) => <String, Object?>{
      'ticker': 'KX-1',
      'yesBids': <Object?>[
        <String, Object?>{'price': '0.41', 'quantity': '10.00'},
      ],
      'noBids': <Object?>[],
      'impliedYesAsk': null,
      'impliedNoAsk': '0.59',
    }..['ticker'] = 'KX-2';
    await expectLater(source.orderbook('KX-1'), throwsFormatException);
  });

  test('a ticker outside the server pattern is never sent', () async {
    for (final ticker in <String>['', 'kx-1', '../me', 'KX/1', 'KX?a=1']) {
      await expectLater(
        source.detail(ticker),
        throwsA(isA<NotFoundException>()),
        reason: ticker,
      );
      await expectLater(
        source.candles(ticker, CandleRange.day),
        throwsA(isA<NotFoundException>()),
        reason: ticker,
      );
      await expectLater(
        source.orderbook(ticker),
        throwsA(isA<NotFoundException>()),
        reason: ticker,
      );
    }
    expect(api.calls, isEmpty);
  });

  test('an answer about another market or range is malformed', () async {
    api.respond = (_) => _market('KX-2');
    await expectLater(source.detail('KX-1'), throwsFormatException);

    api.respond = (_) => _series('KX-2', '1W');
    await expectLater(
      source.candles('KX-1', CandleRange.week),
      throwsFormatException,
    );

    api.respond = (_) => _series('KX-1', '1D');
    await expectLater(
      source.candles('KX-1', CandleRange.week),
      throwsFormatException,
    );
  });

  test('errors from the client pass through unchanged', () async {
    api.respond = (_) => throw const ServerException(statusCode: 503);

    await expectLater(
      source.list(MarketQuery()),
      throwsA(isA<ServerException>()),
    );
    await expectLater(source.detail('KX-1'), throwsA(isA<ServerException>()));
  });
}
