import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/view_state.dart';

String _describe(ViewState<String> state) => switch (state) {
  ViewIdle() => 'idle',
  ViewLoading() => 'loading',
  ViewData(:final data) => 'data:$data',
  ViewEmpty() => 'empty',
  ViewFailure(:final failure) => 'failure:${failure.messageKey}',
};

void main() {
  group('ViewState', () {
    test('each case is matched by an exhaustive switch', () {
      const states = <ViewState<String>>[
        ViewIdle(),
        ViewLoading(),
        ViewData('markets'),
        ViewEmpty(),
        ViewFailure(NetworkFailure()),
      ];

      expect(states.map(_describe), <String>[
        'idle',
        'loading',
        'data:markets',
        'empty',
        'failure:failure.network',
      ]);
    });

    test('a const case without a type argument fits any ViewState<T>', () {
      const ViewState<int> idle = ViewIdle();
      const ViewState<List<String>> loading = ViewLoading();

      expect(idle, isA<ViewIdle<int>>());
      expect(loading, isA<ViewLoading<List<String>>>());
    });
  });
}
