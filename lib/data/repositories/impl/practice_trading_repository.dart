import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/datasources/remote/practice_remote_data_source.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/trading_repository.dart';

/// Phase 1: practice points, which have no cash value.
final class PracticeTradingRepository implements TradingRepository {
  const PracticeTradingRepository({
    required this._remote,
    this._logger = const SilentLogger(),
  });

  final PracticeRemoteDataSource _remote;
  final AppLogger _logger;

  @override
  Future<Result<OrderFill>> placeOrder(
    OrderRequest request, {
    required String idempotencyKey,
  }) => ErrorMapper.guard(
    () => _remote.placeOrder(request, idempotencyKey: idempotencyKey),
    logger: _logger,
  );

  @override
  Future<Result<Portfolio>> portfolio() =>
      ErrorMapper.guard(_remote.portfolio, logger: _logger);

  @override
  Future<Result<PracticePosition?>> position(String ticker) =>
      ErrorMapper.guard<PracticePosition?>(() async {
        try {
          return await _remote.position(ticker);
        } on NotFoundException {
          return null;
        }
      }, logger: _logger);

  @override
  Future<Result<ClosedPosition>> closePosition(
    String ticker, {
    required String idempotencyKey,
  }) => ErrorMapper.guard(
    () => _remote.closePosition(ticker, idempotencyKey: idempotencyKey),
    logger: _logger,
  );

  @override
  Future<Result<ActivityPage>> activity({String? cursor}) => ErrorMapper.guard(
    () => _remote.activity(cursor: cursor),
    logger: _logger,
  );
}
