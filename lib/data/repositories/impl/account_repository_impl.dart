import 'dart:async';

import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/ttl_cache.dart';
import 'package:foresight/data/datasources/remote/account_remote_data_source.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/repositories/account_repository.dart';

final class AccountRepositoryImpl implements AccountRepository {
  AccountRepositoryImpl({
    required this._remote,
    required this._session,
    this._demoOtherSessions,
    DateTime Function()? now,
    this._logger = const SilentLogger(),
  }) : _cache = TtlCache<Account>(ttl: cacheTtl, now: now) {
    // Any session change may mean another user: drop what was loaded.
    _subscription = _session.events.listen((_) => _cache.clear());
  }

  static const cacheTtl = Duration(minutes: 1);

  final AccountRemoteDataSource _remote;
  final SessionManager _session;
  final int? _demoOtherSessions;
  int? _demoEndedGeneration;
  final AppLogger _logger;
  final TtlCache<Account> _cache;
  late final StreamSubscription<SessionEvent> _subscription;

  @override
  Future<Result<Account>> me({bool refresh = false}) => ErrorMapper.guard(() {
    if (refresh) _cache.clear();
    return _cache.getOrLoad(_remote.me);
  }, logger: _logger);

  @override
  Future<Result<int>> otherSessions() => ErrorMapper.guard(() async {
    final demo = _demoOtherSessions;
    if (demo == null) return await _remote.otherSessions();
    return _demoEndedGeneration == _session.sessionGeneration ? 0 : demo;
  }, logger: _logger);

  @override
  Future<Result<void>> endOtherSessions() => ErrorMapper.guard(() async {
    if (_demoOtherSessions == null) {
      await _remote.endOtherSessions();
    } else {
      _demoEndedGeneration = _session.sessionGeneration;
    }
  }, logger: _logger);

  @override
  Future<Result<void>> setDateOfBirth(DateTime dateOfBirth) =>
      ErrorMapper.guard(
        () => _remote.setDateOfBirth(dateOfBirth),
        logger: _logger,
      );

  @override
  Future<Result<void>> requestRealMoneyNotification() =>
      ErrorMapper.guard(_remote.requestRealMoneyNotification, logger: _logger);

  @override
  Future<Result<Disclosures>> acceptDisclosures(String version) =>
      ErrorMapper.guard(() async {
        final generation = _cache.generation;
        final disclosures = await _remote.acceptDisclosures(version);
        _cache.update(
          generation,
          (account) => account.copyWith(disclosures: disclosures),
        );
        return disclosures;
      }, logger: _logger);

  @override
  Future<Result<Account>> updateDisplayName(String name) =>
      ErrorMapper.guard(() async {
        final generation = _cache.generation;
        final account = await _remote.updateDisplayName(name);
        _cache.update(generation, (_) => account);
        return account;
      }, logger: _logger);

  @override
  Future<Result<void>> requestDeletionCode() =>
      ErrorMapper.guard(_remote.requestDeletionCode, logger: _logger);

  @override
  Future<Result<void>> deleteAccount(String code) =>
      ErrorMapper.guard(() async {
        final generation = _session.sessionGeneration;
        await _remote.deleteAccount(code);
        if (generation != _session.sessionGeneration) return;
        _cache.clear();
        // The account is gone, so the logout call inside may fail; sign-out
        // tolerates that and always ends the session here.
        await _session.signOut();
      }, logger: _logger);

  /// Stops listening to the session. For tests; the app keeps one for life.
  Future<void> dispose() => _subscription.cancel();
}
