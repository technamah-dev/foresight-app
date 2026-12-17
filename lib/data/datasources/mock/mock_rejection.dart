/// An error answer from the dev flavour's mock API: `MockApiInterceptor`
/// rejects the request with [status] and `{"error": {"code": code}}`, as the
/// backend would.
final class MockRejection implements Exception {
  const MockRejection(this.status, this.code);

  const MockRejection.notFound() : status = 404, code = 'not_found';

  final int status;
  final String code;

  @override
  String toString() => 'MockRejection($status, $code)';
}
