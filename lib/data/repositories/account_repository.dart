import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/account.dart';

/// The signed-in user's account.
abstract interface class AccountRepository {
  /// Kept for a minute; every session change clears it. [refresh] reads it
  /// from the server again, as after a Pro purchase.
  Future<Result<Account>> me({bool refresh = false});

  /// Counts other signed-in sessions, including those awaiting refresh.
  Future<Result<int>> otherSessions();

  /// Keeps this session and its local credentials intact.
  Future<Result<void>> endOtherSessions();

  /// Under the region's minimum age is a `ValidationFailure`.
  Future<Result<void>> setDateOfBirth(DateTime dateOfBirth);

  /// Asks to be told when real-money trading is available.
  Future<Result<void>> requestRealMoneyNotification();

  /// Records that the user accepted disclosures [version]; the server stamps
  /// the time.
  Future<Result<Disclosures>> acceptDisclosures(String version);

  Future<Result<void>> requestDeletionCode();

  /// Deletes the account on the server, then signs out on this device.
  Future<Result<void>> deleteAccount(String code);

  /// Saves the name friends see, and keeps the account up to date.
  /// `RefusedFailure` when the server will not take the name.
  Future<Result<Account>> updateDisplayName(String name);
}
