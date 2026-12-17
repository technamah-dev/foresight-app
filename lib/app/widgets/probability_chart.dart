import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_typography.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:get/get.dart';

/// The chance over time as a line. The y axis fits the data, spans at least
/// [minSpan], and is labelled at its top and bottom. Screen readers get a
/// one-line summary instead of the drawing.
class ProbabilityChart extends StatelessWidget {
  const ProbabilityChart({
    required this.points,
    required this.range,
    this.height = defaultHeight,
    super.key,
  });

  /// Oldest first, as `CandleSeries.points` gives them.
  final List<ChartPoint> points;
  final CandleRange range;
  final double height;

  static const double defaultHeight = 180;

  /// Ten percentage points, in ten-thousandths: a flat market still draws
  /// as a line in the middle, not as noise stretched over the whole height.
  static const int minSpan = 1000;

  /// The y axis for [points], in ten-thousandths: whole percentage points
  /// that hold every point, at least [minSpan] apart and centred on the
  /// data when it is flatter than that, inside 0 to 100%.
  static ({int low, int high}) bounds(List<ChartPoint> points) {
    const one = 10000;
    var low = one;
    var high = 0;
    for (final point in points) {
      low = math.min(low, point.chance.tenThousandths);
      high = math.max(high, point.chance.tenThousandths);
    }
    var bottom = low ~/ 100 * 100;
    var top = (high + 99) ~/ 100 * 100;
    if (top - bottom < minSpan) {
      final middle = ((low + high) ~/ 2 + 50) ~/ 100 * 100;
      bottom = math.min(bottom, middle - minSpan ~/ 2);
      top = math.max(top, middle + minSpan ~/ 2);
      if (bottom < 0) (bottom, top) = (0, top - bottom);
      if (top > one) (bottom, top) = (bottom - (top - one), one);
    }
    return (low: bottom, high: top);
  }

  /// "Chance over the last week: 38% to 43%", from the first point to the
  /// last.
  static String summary(List<ChartPoint> points, CandleRange range) =>
      'chart.summary'.trParams(<String, String>{
        'range': 'chart.range_label.${range.name}'.tr,
        'from': '${points.first.chance.percent}%',
        'to': '${points.last.chance.percent}%',
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    if (points.length < 2) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'chart.empty'.tr,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final bounds = ProbabilityChart.bounds(points);
    final label = AppTypography.caption.copyWith(color: muted);
    return Semantics(
      label: summary(points, range),
      image: true,
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: ProbabilityChartPainter(
                    points: points,
                    low: bounds.low,
                    high: bounds.high,
                    line: SemanticColors.of(context).yes,
                    grid: theme.colorScheme.outlineVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s8),
            Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text('${bounds.high ~/ 100}%', style: label),
                Text('${bounds.low ~/ 100}%', style: label),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Draws [points] between [low] and [high] (ten-thousandths): a grid line at
/// each bound, a soft fill under the line, the line, and a dot on the last
/// point. Points are placed by time, or evenly if they share one instant.
class ProbabilityChartPainter extends CustomPainter {
  ProbabilityChartPainter({
    required this.points,
    required this.low,
    required this.high,
    required this.line,
    required this.grid,
  });

  final List<ChartPoint> points;
  final int low;
  final int high;
  final Color line;
  final Color grid;

  static const double strokeWidth = 2;
  static const double dotRadius = 3.5;
  static const double fillOpacity = 0.24;

  /// Keeps the line, the dot and the grid inside the canvas.
  static const double inset = dotRadius;

  /// Where each point lands in a canvas of [size].
  List<Offset> offsets(Size size) {
    final first = points.first.time.microsecondsSinceEpoch;
    final span = points.last.time.microsecondsSinceEpoch - first;
    final width = size.width - inset * 2;
    final height = size.height - inset * 2;
    return <Offset>[
      for (final (index, point) in points.indexed)
        Offset(
          inset +
              width *
                  (span > 0
                      ? (point.time.microsecondsSinceEpoch - first) / span
                      : index / (points.length - 1)),
          inset +
              height * (1 - (point.chance.tenThousandths - low) / (high - low)),
        ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    canvas
      ..drawLine(const Offset(0, inset), Offset(size.width, inset), gridPaint)
      ..drawLine(
        Offset(0, size.height - inset),
        Offset(size.width, size.height - inset),
        gridPaint,
      );

    final offsets = this.offsets(size);
    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (final offset in offsets.skip(1)) {
      path.lineTo(offset.dx, offset.dy);
    }
    final fill = Path.from(path)
      ..lineTo(offsets.last.dx, size.height - inset)
      ..lineTo(offsets.first.dx, size.height - inset)
      ..close();
    canvas
      ..drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              line.withValues(alpha: fillOpacity),
              line.withValues(alpha: .01),
            ],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(offsets.last, dotRadius, Paint()..color = line);
  }

  @override
  bool shouldRepaint(ProbabilityChartPainter oldDelegate) =>
      !identical(points, oldDelegate.points) ||
      low != oldDelegate.low ||
      high != oldDelegate.high ||
      line != oldDelegate.line ||
      grid != oldDelegate.grid;
}

/// The chart's range tabs: 1D, 1W, 1M and All. Reports only a change.
class ChartRangeTabs extends StatelessWidget {
  const ChartRangeTabs({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final CandleRange selected;
  final ValueChanged<CandleRange> onSelected;

  @override
  Widget build(BuildContext context) => SegmentedButton<CandleRange>(
    segments: <ButtonSegment<CandleRange>>[
      for (final range in CandleRange.values)
        ButtonSegment<CandleRange>(
          value: range,
          label: Text('chart.range.${range.name}'.tr),
          tooltip: 'chart.range_tooltip.${range.name}'.tr,
        ),
    ],
    selected: <CandleRange>{selected},
    showSelectedIcon: false,
    onSelectionChanged: (selection) {
      final range = selection.single;
      if (range != selected) onSelected(range);
    },
  );
}
