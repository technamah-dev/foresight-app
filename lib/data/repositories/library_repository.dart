import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market_notice.dart';

abstract interface class LibraryRepository {
  Future<Result<List<String>>> saved();
  Future<Result<void>> setSaved(String ticker, {required bool saved});
  Future<Result<List<MarketNotice>>> notices();
  Future<Result<void>> markRead(String id);
}
