import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:foresight/core/security/redactor.dart';
import 'package:foresight/core/utils/logger.dart';

/// One debug line per request, response and error: method, path, masked
/// query, status and duration. Never headers or bodies.
///
/// Debug builds only: the integrator adds it when `!kReleaseMode`.
final class RedactingLogInterceptor extends Interceptor {
  RedactingLogInterceptor({
    required this._logger,
    @visibleForTesting DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final AppLogger _logger;
  final DateTime Function() _now;

  /// Query parameters whose values are shown; every other value is masked.
  static const Set<String> visibleQueryKeys = <String>{
    'category',
    'status',
    'range',
  };

  static const _startedAt = 'foresight.log_started_at';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startedAt] = _now();
    _logger.debug('→ ${options.method} ${_pathWithQuery(options)}');
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final options = response.requestOptions;
    _logger.debug(
      '← ${response.statusCode} ${options.method} ${_path(options)} '
      '${_elapsedMs(options)}ms',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final options = err.requestOptions;
    final outcome = err.response?.statusCode?.toString() ?? err.type.name;
    _logger.debug(
      '✕ $outcome ${options.method} ${_path(options)} '
      '${_elapsedMs(options)}ms',
    );
    handler.next(err);
  }

  int _elapsedMs(RequestOptions options) {
    final startedAt = options.extra[_startedAt];
    if (startedAt is! DateTime) return 0;
    return _now().difference(startedAt).inMilliseconds;
  }

  static String _path(RequestOptions options) {
    final path = options.path;
    final queryStart = path.indexOf('?');
    final bare = queryStart < 0 ? path : path.substring(0, queryStart);
    if (bare.startsWith('/alerts/')) return '/alerts/${Redactor.mask}';
    return bare;
  }

  static String _pathWithQuery(RequestOptions options) {
    final query = <String, Object?>{
      ..._embeddedQuery(options.path),
      ...options.queryParameters,
    };
    if (query.isEmpty) return _path(options);
    final parts = <String>[
      for (final MapEntry(:key, :value) in query.entries)
        if (value != null) '$key=${_queryValue(key, value)}',
    ];
    if (parts.isEmpty) return _path(options);
    return '${_path(options)}?${parts.join('&')}';
  }

  static Map<String, String> _embeddedQuery(String path) {
    final queryStart = path.indexOf('?');
    if (queryStart < 0) return const <String, String>{};
    try {
      return Uri.splitQueryString(path.substring(queryStart + 1));
    } on Object {
      // A bad escape throws ArgumentError, bad UTF-8 FormatException.
      return const <String, String>{'query': Redactor.mask};
    }
  }

  static String _queryValue(String key, Object value) {
    if (!visibleQueryKeys.contains(key)) return Redactor.mask;
    return value is Iterable<Object?> ? value.join(',') : '$value';
  }
}
