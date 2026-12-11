import 'dart:math' as math;
import 'dart:ui' show Color;

/// WCAG 2.x contrast ratio between two OPAQUE colours, from 1.0 to 21.0.
///
/// `Color.computeLuminance` is the WCAG relative luminance and ignores alpha:
/// blend a translucent foreground first with `Color.alphaBlend(fg, bg)`.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

/// WCAG AA for normal-size text.
const double wcagAaNormalText = 4.5;
