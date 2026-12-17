// Fails when view models or repositories fall below the coverage floor in
// build prompt §11. Run by tool/check.sh after `flutter test --coverage`.
//
//   dart run tool/coverage_floor.dart [coverage/lcov.info]
import 'dart:io';

/// Build prompt §11: "at least 80% for ViewModels and repositories".
const double coverageFloor = 80;

/// The groups the floor applies to, by name, with the files each holds.
final Map<String, bool Function(String path)> coverageGroups =
    <String, bool Function(String path)>{
      'View models': (path) => path.endsWith('_view_model.dart'),
      'Repositories': (path) => path.startsWith('lib/data/repositories/'),
    };

/// Lines found and lines hit in one source file.
typedef FileCoverage = ({int found, int hit});

/// Reads an lcov report into line counts per source file. Counts DA lines
/// rather than LF/LH, so a report without summaries still reads.
Map<String, FileCoverage> parseLcov(String report) {
  final files = <String, FileCoverage>{};
  String? current;
  for (final raw in report.split('\n')) {
    final line = raw.trim();
    if (line.startsWith('SF:')) {
      current = line.substring(3).replaceAll(r'\', '/');
      files.putIfAbsent(current, () => (found: 0, hit: 0));
    } else if (line.startsWith('DA:') && current != null) {
      final parts = line.substring(3).split(',');
      final hits = parts.length > 1 ? int.tryParse(parts[1]) : null;
      if (hits == null) continue;
      final before = files[current]!;
      files[current] = (
        found: before.found + 1,
        hit: before.hit + (hits > 0 ? 1 : 0),
      );
    } else if (line == 'end_of_record') {
      current = null;
    }
  }
  return files;
}

/// Percentage of lines hit; a file with no lines counts as fully covered.
double percent(FileCoverage coverage) =>
    coverage.found == 0 ? 100 : 100 * coverage.hit / coverage.found;

/// The problems in [files]: each group below [floor] as a whole, each file in
/// a group below it, and each group with no files at all (a report that
/// misses them is not a pass). Empty when everything meets the floor.
List<String> floorProblems(
  Map<String, FileCoverage> files, {
  double floor = coverageFloor,
}) {
  final problems = <String>[];
  for (final MapEntry(key: name, value: holds) in coverageGroups.entries) {
    final members = _members(files, holds);
    if (members.isEmpty) {
      problems.add('$name: no files in the report');
      continue;
    }
    final total = _sum(members.values);
    if (percent(total) < floor) {
      problems.add('$name: ${_format(total)}, below $floor%');
    }
    final paths = members.keys.toList()..sort();
    for (final path in paths) {
      final coverage = members[path]!;
      if (percent(coverage) < floor) {
        problems.add('$path: ${_format(coverage)}, below $floor%');
      }
    }
  }
  return problems;
}

/// A line per group with its total, for the log.
List<String> floorSummary(Map<String, FileCoverage> files) => <String>[
  for (final MapEntry(key: name, value: holds) in coverageGroups.entries)
    '$name: ${_format(_sum(_members(files, holds).values))}',
];

Map<String, FileCoverage> _members(
  Map<String, FileCoverage> files,
  bool Function(String path) holds,
) => <String, FileCoverage>{
  for (final MapEntry(key: path, value: coverage) in files.entries)
    if (holds(path)) path: coverage,
};

FileCoverage _sum(Iterable<FileCoverage> files) {
  var found = 0;
  var hit = 0;
  for (final file in files) {
    found += file.found;
    hit += file.hit;
  }
  return (found: found, hit: hit);
}

String _format(FileCoverage coverage) =>
    '${percent(coverage).toStringAsFixed(1)}% '
    '(${coverage.hit}/${coverage.found} lines)';

void main(List<String> arguments) {
  final path = arguments.isEmpty ? 'coverage/lcov.info' : arguments.first;
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln(
      'coverage floor: $path not found; run flutter test --coverage',
    );
    exit(1);
  }
  final files = parseLcov(file.readAsStringSync());
  floorSummary(files).forEach(stdout.writeln);
  final problems = floorProblems(files);
  if (problems.isEmpty) {
    stdout.writeln('Coverage meets the $coverageFloor% floor.');
    return;
  }
  problems.forEach(stderr.writeln);
  exit(1);
}
