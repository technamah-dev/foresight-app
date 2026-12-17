import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/market_notice.dart';
import 'package:foresight/data/repositories/library_repository.dart';

/// In-memory examples restricted to dev. Reset on account boundaries.
final class MockLibrary implements LibraryRepository {
  MockLibrary(this._session);
  final TokenProvider _session;
  int? _generation;
  bool _paused = false;
  final Set<String> _saved = {};
  final Set<String> _read = {};
  void _reset() {
    if (_generation == _session.sessionGeneration) return;
    _generation = _session.sessionGeneration;
    _saved.clear();
    _read.clear();
    _paused = false;
  }

  @override
  Future<Result<List<String>>> saved() async {
    _reset();
    return Ok(_saved.toList().reversed.toList());
  }

  @override
  Future<Result<void>> setSaved(String ticker, {required bool saved}) async {
    _reset();
    if (saved) {
      _saved.add(ticker);
    } else {
      _saved.remove(ticker);
    }
    return const Ok<void>(null);
  }

  @override
  Future<Result<NoticeFeed>> notices() async {
    _reset();
    return Ok((
      pushPaused: _paused,
      items: <MarketNotice>[
        for (final (id, ticker, type, day) in const [
          ('demo1', 'SAMPLE-BTC-27JAN-100K', AlertType.priceMove, 15),
          ('demo2', 'SAMPLE-GDP-26Q3', AlertType.result, 12),
        ])
          MarketNotice(
            Alert(
              id: id,
              ticker: ticker,
              type: type,
              createdAt: DateTime.utc(2026, 12, day, 10),
            ),
            read: _read.contains(id),
          ),
      ],
    ));
  }

  @override
  Future<Result<void>> markRead(String id) async {
    _reset();
    _read.add(id);
    return const Ok<void>(null);
  }

  @override
  Future<Result<void>> markBatch(List<String> ids) async {
    _reset();
    _read.addAll(ids);
    return const Ok<void>(null);
  }

  @override
  Future<Result<void>> setPushPaused({required bool paused}) async {
    _reset();
    _paused = paused;
    return const Ok<void>(null);
  }
}
