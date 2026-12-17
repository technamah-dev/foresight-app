import 'package:flutter_test/flutter_test.dart';

import '../../tool/coverage_floor.dart';

String _record(String path, List<int> hits) => [
  'SF:$path',
  for (final (index, count) in hits.indexed) 'DA:${index + 1},$count',
  'LF:${hits.length}',
  'LH:${hits.where((count) => count > 0).length}',
  'end_of_record',
].join('\n');

/// [hit] of ten lines covered.
String _file(String path, int hit) =>
    _record(path, [...List.filled(hit, 3), ...List.filled(10 - hit, 0)]);

void main() {
  const viewModel = 'lib/modules/home/home_view_model.dart';
  const otherViewModel = 'lib/modules/markets/markets_view_model.dart';
  const repository = 'lib/data/repositories/impl/market_repository_impl.dart';

  test('the floor is the 80% in build prompt §11', () {
    expect(coverageFloor, 80);
  });

  test('reads line counts per file from DA lines', () {
    final files = parseLcov(
      [
        _record(viewModel, [1, 0, 4, 0]),
        _record(r'lib\data\repositories\a.dart', [0, 0]),
        'SF:lib/empty.dart\nend_of_record',
        'DA:9,9',
      ].join('\n'),
    );

    expect(files[viewModel], (found: 4, hit: 2));
    expect(files['lib/data/repositories/a.dart'], (found: 2, hit: 0));
    expect(files['lib/empty.dart'], (found: 0, hit: 0));
    expect(files, hasLength(3));
    expect(percent(files['lib/empty.dart']!), 100);
  });

  test('passes when every group and file meets the floor', () {
    final files = parseLcov(
      [
        _file(viewModel, 8),
        _file(repository, 10),
        _file('lib/core/other.dart', 0),
      ].join('\n'),
    );

    expect(floorProblems(files), isEmpty);
    expect(floorSummary(files), [
      'View models: 80.0% (8/10 lines)',
      'Repositories: 100.0% (10/10 lines)',
    ]);
  });

  test('names a file below the floor even when its group passes', () {
    final files = parseLcov(
      [
        _file(viewModel, 7),
        _file(otherViewModel, 10),
        _file(repository, 10),
      ].join('\n'),
    );

    expect(floorProblems(files), [
      '$viewModel: 70.0% (7/10 lines), below 80.0%',
    ]);
  });

  test('names a group below the floor and each file in it', () {
    final files = parseLcov(
      [
        _file(viewModel, 10),
        _file(repository, 5),
        _file('lib/data/repositories/impl/b.dart', 6),
      ].join('\n'),
    );

    expect(floorProblems(files), [
      'Repositories: 55.0% (11/20 lines), below 80.0%',
      'lib/data/repositories/impl/b.dart: 60.0% (6/10 lines), below 80.0%',
      '$repository: 50.0% (5/10 lines), below 80.0%',
    ]);
  });

  test('a report with no view models or repositories fails', () {
    expect(floorProblems(parseLcov(_file('lib/main.dart', 10))), [
      'View models: no files in the report',
      'Repositories: no files in the report',
    ]);
  });

  test('the floor can be changed for a check', () {
    final files = parseLcov(
      [_file(viewModel, 9), _file(repository, 9)].join('\n'),
    );
    expect(floorProblems(files, floor: 95), hasLength(4));
  });
}
