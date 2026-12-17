import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_colors.dart';

const String _contextDoc = 'docs/Foresight_Project_Context.md';

/// Every colour token, by name, as given in the context doc.
const Map<String, (Color, int)> _tokens = <String, (Color, int)>{
  'ink': (AppColors.ink, 0xFF0F172A),
  'white': (AppColors.white, 0xFFFFFFFF),
  'surface': (AppColors.surface, 0xFFFFFFFF),
  'surfaceSubtle': (AppColors.surfaceSubtle, 0xFFF4F6FC),
  'surfaceMuted': (AppColors.surfaceMuted, 0xFFE9EEFA),
  'textMuted': (AppColors.textMuted, 0xFF55647C),
  'textSecondary': (AppColors.textSecondary, 0xFF475569),
  'border': (AppColors.border, 0xFFE2E8F0),
  'borderStrong': (AppColors.borderStrong, 0xFF7987A2),
  'yes': (AppColors.yes, 0xFF1D4ED8),
  'yesContainer': (AppColors.yesContainer, 0xFFE0E9FF),
  'no': (AppColors.no, 0xFFC1400C),
  'noContainer': (AppColors.noContainer, 0xFFFFEBDD),
  'pro': (AppColors.pro, 0xFF5B21B6),
  'proContainer': (AppColors.proContainer, 0xFFF1ECFF),
  'proContainerSubtle': (AppColors.proContainerSubtle, 0xFFF6F2FF),
  'warning': (AppColors.warning, 0xFF9A3412),
  'warningContainer': (AppColors.warningContainer, 0xFFFFF1E8),
};

/// The hex values in the "Design tokens" table of the context doc.
Set<int> _docTokenColours() {
  final doc = File(_contextDoc).readAsStringSync();
  final start = doc.indexOf('### Design tokens');
  expect(start, isNot(-1), reason: 'Design tokens section missing');
  final end = doc.indexOf('\n#', start + 1);
  final section = doc.substring(start, end == -1 ? doc.length : end);
  return RegExp('#([0-9A-Fa-f]{6})')
      .allMatches(section)
      .map((m) => 0xFF000000 | int.parse(m.group(1)!, radix: 16))
      .toSet();
}

void main() {
  test('every token has the value from the context doc', () {
    for (final MapEntry(key: name, value: (colour, expected))
        in _tokens.entries) {
      expect(colour.toARGB32(), expected, reason: name);
      expect(colour.a, 1, reason: '$name must be opaque');
    }
  });

  test('AppColors and the context doc token table list the same colours', () {
    final inCode = _tokens.values.map((t) => t.$1.toARGB32()).toSet();

    expect(inCode, _docTokenColours());
  });
}
