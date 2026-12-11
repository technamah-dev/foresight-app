import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';

String _describe(Result<int> result) => switch (result) {
  Ok(:final value) => 'ok:$value',
  Err(:final failure) => 'err:${failure.messageKey}',
};

void main() {
  group('Result', () {
    test('Ok carries the value', () {
      const Result<int> result = Ok(42);
      expect(_describe(result), 'ok:42');
    });

    test('Err carries the failure', () {
      const Result<int> result = Err(TimeoutFailure());
      expect(_describe(result), 'err:failure.timeout');
    });

    test('Ok accepts a null value for nullable types', () {
      const Result<String?> result = Ok(null);
      expect(
        result,
        isA<Ok<String?>>().having((ok) => ok.value, 'value', null),
      );
    });

    test('const instances with the same value are identical', () {
      expect(identical(const Ok(1), const Ok(1)), isTrue);
    });
  });
}
