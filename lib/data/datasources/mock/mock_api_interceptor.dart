import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/datasources/mock/mock_rejection.dart';
import 'package:foresight/data/datasources/mock/mock_routes.dart';

/// Answers every request from the JSON fixtures under `assets/mocks` in the
/// dev flavour (`Env.useMockData`), so the app runs with no backend.
///
/// It must be the last interceptor. The real ones before it (request id,
/// App Check, auth, retry, logging) still run, and its answers go through the
/// response and error interceptors exactly like network answers. It never
/// calls `handler.next`, so no request leaves the device.
final class MockApiInterceptor extends Interceptor {
  MockApiInterceptor({
    required this._fixtures,
    List<MockRoute>? routes,
    this._latency = const Duration(milliseconds: 250),
    Future<void> Function(Duration)? delay,
  }) : _routes = routes ?? MockRoutes.all,
       _delay = delay ?? _wait;

  final FixtureLoader _fixtures;
  final List<MockRoute> _routes;
  final Duration _latency;
  final Future<void> Function(Duration) _delay;

  /// Error code of the 404 answer for an unknown route or ticker.
  static const notFoundCode = 'not_found';

  /// Error code of the 500 answer when a fixture cannot be read.
  static const fixtureErrorCode = 'mock_fixture_unreadable';

  static Future<void> _wait(Duration duration) =>
      Future<void>.delayed(duration);

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    await _delay(_latency);
    final path = _withoutQuery(options.path);
    final method = options.method.toUpperCase();
    for (final route in _routes) {
      if (route.method != method) continue;
      final match = route.pattern.firstMatch(path);
      if (match == null) continue;
      await _answer(route, match, options, handler);
      return;
    }
    // true: the error interceptors see it, as they would a network error.
    handler.reject(_failure(options, 404, notFoundCode), true);
  }

  Future<void> _answer(
    MockRoute route,
    RegExpMatch match,
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final query = _queryOf(options);
    final fixture = _fixtureFor(route, match, query);
    if (fixture == null) {
      if (!await _respond(route, null, match, query, options, handler)) {
        return;
      }
      handler.resolve(
        Response<Object?>(requestOptions: options, statusCode: route.status),
        true,
      );
      return;
    }
    final Object? body;
    try {
      body = await _fixtures.loadJson(fixture);
    } on Object catch (error) {
      // rootBundle reports a missing asset with a FlutterError. A ticker with
      // no detail fixture is a market that does not exist.
      final unknownTicker =
          error is FlutterError && route.fixtureForMatch != null;
      handler.reject(
        unknownTicker
            ? _failure(options, 404, notFoundCode)
            : _failure(options, 500, fixtureErrorCode),
        true,
      );
      return;
    }
    if (body is Map<String, Object?>) {
      if (route.substituteTicker) body['ticker'] = match[1];
      for (final key in route.substituteQuery) {
        final value = query[key];
        if (value is String) body[key] = value;
      }
      final request = options.data;
      if (request is Map<String, Object?>) {
        for (final key in route.echoRequest) {
          if (!request.containsKey(key)) continue;
          final value = request[key];
          // Scalars only: a list or an object is not echoed.
          if (value == null ||
              value is String ||
              value is num ||
              value is bool) {
            body[key] = value;
          }
        }
      }
    }
    final transformed = route.transform?.call(body, query) ?? body;
    final answer = _Answer();
    if (!await _respond(
      route,
      transformed,
      match,
      query,
      options,
      handler,
      answer,
    )) {
      return;
    }
    // true: the response interceptors see it, as they would a network answer.
    handler.resolve(
      Response<Object?>(
        requestOptions: options,
        statusCode: route.status,
        data: route.respond == null ? transformed : answer.body,
        headers: Headers.fromMap(<String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        }),
      ),
      true,
    );
  }

  /// Runs the route's [MockRoute.respond], if any, into [answer]. False
  /// when it rejected the request, which has then been answered.
  static Future<bool> _respond(
    MockRoute route,
    Object? body,
    RegExpMatch match,
    Map<String, Object?> query,
    RequestOptions options,
    RequestInterceptorHandler handler, [
    _Answer? answer,
  ]) async {
    final respond = route.respond;
    if (respond == null) return true;
    final key = options.headers[ApiHeaders.idempotencyKey];
    try {
      final result = await respond(
        body,
        MockCall(
          match: match,
          query: query,
          data: options.data,
          idempotencyKey: key is String ? key : null,
        ),
      );
      answer?.body = result;
      return true;
    } on MockRejection catch (rejection) {
      handler.reject(_failure(options, rejection.status, rejection.code), true);
      return false;
    }
  }

  static String? _fixtureFor(
    MockRoute route,
    RegExpMatch match,
    Map<String, Object?> query,
  ) {
    final forMatch = route.fixtureForMatch;
    if (forMatch != null) return forMatch(match);
    final cursor = query['cursor'];
    return (cursor is String ? route.pages[cursor] : null) ?? route.fixture;
  }

  static String _withoutQuery(String path) {
    final queryStart = path.indexOf('?');
    return queryStart < 0 ? path : path.substring(0, queryStart);
  }

  // The query written into the path, then `queryParameters` on top.
  static Map<String, Object?> _queryOf(RequestOptions options) {
    final path = options.path;
    final queryStart = path.indexOf('?');
    var embedded = const <String, String>{};
    if (queryStart >= 0) {
      try {
        embedded = Uri.splitQueryString(path.substring(queryStart + 1));
      } on Object {
        // A bad escape (ArgumentError) or bad UTF-8 (FormatException): the
        // query is ignored, as a lenient server would.
      }
    }
    return <String, Object?>{...embedded, ...options.queryParameters};
  }

  static DioException _failure(
    RequestOptions options,
    int status,
    String code,
  ) => DioException.badResponse(
    statusCode: status,
    requestOptions: options,
    response: Response<Object?>(
      requestOptions: options,
      statusCode: status,
      data: <String, Object?>{
        'error': <String, Object?>{'code': code},
      },
    ),
  );
}

final class _Answer {
  Object? body;
}
