import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/data/models/points.dart';
import 'package:get/get.dart';

/// An amount of practice points with its unit: "10,000 points". Never a
/// currency symbol: points have no cash value.
///
/// [PointsText.change] shows a profit or loss as "▲ 1.00 points" or
/// "▼ 21 points", and reads it out as "Up 1.00 points": the direction is in
/// the arrow and the words, never in colour alone.
class PointsText extends StatelessWidget {
  const PointsText(this.points, {this.style, this.textAlign, super.key})
    : _change = false;

  const PointsText.change(this.points, {this.style, this.textAlign, super.key})
    : _change = true;

  final Points points;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool _change;

  /// "1 point", "1.50 points", "10,000 points"; [points] is shown without
  /// its sign when [unsigned].
  static String amount(Points points, {bool unsigned = false}) {
    final shown = unsigned && points.isNegative ? -points : points;
    final params = <String, String>{'amount': Formatters.points(shown)};
    return (shown == Points.whole(1) ? 'points.one' : 'points.many').trParams(
      params,
    );
  }

  /// What the text says, also used by screen readers.
  static String label(Points points, {bool change = false}) {
    if (!change || points == Points.zero) return amount(points);
    final params = <String, String>{'amount': amount(points, unsigned: true)};
    return (points.isNegative ? 'points.down_label' : 'points.up_label')
        .trParams(params);
  }

  /// What [PointsText.change] shows: "▲ 1.00 points", "▼ 21 points", or
  /// the plain amount for no change. Read it out with [label].
  static String changeText(Points points) => points == Points.zero
      ? amount(points)
      : (points.isNegative ? 'points.down' : 'points.up').trParams(
          <String, String>{'amount': amount(points, unsigned: true)},
        );

  @override
  Widget build(BuildContext context) {
    final text = _change ? changeText(points) : amount(points);
    return Semantics(
      label: label(points, change: _change),
      excludeSemantics: true,
      child: Text(text, style: style, textAlign: textAlign),
    );
  }
}
