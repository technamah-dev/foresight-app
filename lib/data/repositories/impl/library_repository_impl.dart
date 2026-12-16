import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/datasources/remote/notices_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/watchlist_remote_data_source.dart';
import 'package:foresight/data/models/market_notice.dart';
import 'package:foresight/data/repositories/library_repository.dart';

final class LibraryRepositoryImpl implements LibraryRepository {
  const LibraryRepositoryImpl(this._watches, this._notices);
  final WatchlistRemoteDataSource _watches;
  final NoticesRemoteDataSource _notices;
  @override
  Future<Result<List<String>>> saved() => ErrorMapper.guard(_watches.list);
  @override
  Future<Result<void>> setSaved(String ticker, {required bool saved}) =>
      ErrorMapper.guard(
        () => saved ? _watches.add(ticker) : _watches.remove(ticker),
      );
  @override
  Future<Result<NoticeFeed>> notices() => ErrorMapper.guard(_notices.list);
  @override
  Future<Result<void>> markRead(String id) =>
      ErrorMapper.guard(() => _notices.markRead(id));
  @override
  Future<Result<void>> markBatch(List<String> ids) =>
      ErrorMapper.guard(() => _notices.markBatch(ids));
  @override
  Future<Result<void>> setPushPaused({required bool paused}) =>
      ErrorMapper.guard(() => _notices.setPushPaused(paused: paused));
}
