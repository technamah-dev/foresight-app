import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_theme.dart';

/// A rising sun between two tilted horizons. Shared with the launcher. It
/// keeps its light colours in dark mode too (Sprint 22 spec D2).
class ForesightMark extends StatelessWidget {
  const ForesightMark({this.size = 36, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .29),
    child: CustomPaint(
      size: Size.square(size),
      painter: const ForesightPainter(AppTheme.lightColorScheme),
    ),
  );
}

class ForesightPainter extends CustomPainter {
  const ForesightPainter(this.colors);

  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 100, size.height / 100)
      ..drawRect(
        const Rect.fromLTWH(0, 0, 100, 100),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colors.secondary,
              Color.lerp(colors.secondary, colors.tertiary, .65)!,
            ],
          ).createShader(const Rect.fromLTWH(0, 0, 100, 100)),
      )
      ..translate(50, 50)
      ..rotate(-math.pi / 7);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 8
      ..color = colors.onSecondary;
    canvas
      ..drawPath(
        Path()
          ..moveTo(-34, 1)
          ..quadraticBezierTo(0, -44, 34, 1),
        stroke,
      )
      ..drawCircle(Offset.zero, 10, Paint()..color = colors.onSecondary)
      ..drawPath(
        Path()
          ..moveTo(-27, 13)
          ..quadraticBezierTo(0, 36, 27, 13),
        stroke..color = colors.secondaryContainer,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(ForesightPainter oldDelegate) =>
      oldDelegate.colors != colors;
}

/// Decorative contours always stay behind the content. They are independent
/// of market data and never appear on a plot.
class Spotlight extends StatelessWidget {
  const Spotlight({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.s20),
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  static const double contourOpacity = .11;
  static List<Color> stops(ColorScheme colors) => [
    Color.lerp(colors.primary, colors.secondary, .24)!,
    Color.lerp(colors.primary, colors.secondary, .68)!,
    Color.lerp(colors.tertiary, colors.secondary, .50)!,
  ];

  /// The brand panel looks the same in dark mode (Sprint 22 spec D2): it
  /// paints with these colours and gives its content the light theme. Content
  /// styled from a context outside the panel takes its colours from here.
  static const ColorScheme colors = AppTheme.lightColorScheme;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: stops(colors),
          ),
        ),
        child: CustomPaint(
          painter: _Contours(colors.onPrimary),
          child: Theme(
            data: AppTheme.light,
            child: Material(
              type: MaterialType.transparency,
              child: onTap == null
                  ? content
                  : Semantics(
                      // Its own node: without it, plain text next to the
                      // panel (the Pro banner, the data credit) joins this
                      // button and is read out as part of it.
                      container: true,
                      button: true,
                      child: InkWell(onTap: onTap, child: content),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Contours extends CustomPainter {
  const _Contours(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        colors: [
          color.withValues(alpha: 0),
          color.withValues(alpha: Spotlight.contourOpacity),
        ],
        stops: const [.35, 1],
      ).createShader(Offset.zero & size);
    final w = size.width;
    final h = size.height;
    for (var i = 0; i < 23; i++) {
      final t = i / 22;
      canvas.drawPath(
        Path()
          ..moveTo(.33 * w, h + 4)
          ..cubicTo(
            w * (.65 + t * .2),
            h * (1.1 - t * .9),
            w * (.85 - t * .34),
            h * (.69 - t * .68),
            w + 4,
            h * (.81 - t * .94),
          ),
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_Contours oldDelegate) => oldDelegate.color != color;
}

/// Decorative symbol accompanying a visible label, never a separate target.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {this.color, this.size = 36, super.key});
  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? Theme.of(context).colorScheme.secondary;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: tone.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(size * .34),
        ),
        child: Icon(icon, size: size * .55, color: tone),
      ),
    );
  }
}

/// A compact introduction for forms and confirmations.
class ScreenHeading extends StatelessWidget {
  const ScreenHeading(this.title, {required this.icon, this.color, super.key});

  final String title;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconTile(icon, size: 42, color: color),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(letterSpacing: -.45),
          ),
        ),
      ],
    ),
  );
}
