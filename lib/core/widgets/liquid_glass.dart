import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'aurora_background.dart';

/// Which part of the light to draw.
enum SheenLayer {
  /// The soft shine band and inner glow. Goes BEHIND the content, so text
  /// and icons stay crisp.
  light,

  /// The bright edge. Goes ON TOP (it only touches the border).
  rim,
}

/// The light on a piece of liquid glass: a bright rim strongest on the
/// side facing the light, and a soft band of shine across the surface.
/// Both follow the phone's tilt, so the glass seems to catch the light as
/// you move it. Ignores touches.
///
/// Only this thin layer repaints when the phone moves; the surface and its
/// content stay as they are.
class LiquidSheen extends StatelessWidget {
  const LiquidSheen({
    super.key,
    required this.radius,
    required this.layer,
    this.strength = 1,
  });

  final double radius;
  final SheenLayer layer;

  /// 1 for cards; a little more for big panels and the nav bar.
  final double strength;

  @override
  Widget build(BuildContext context) {
    final tilt = AuroraScope.tiltOf(context) ?? _still;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _SheenPainter(radius, strength, layer, tilt),
          size: Size.infinite,
        ),
      ),
    );
  }

  static final _still = ValueNotifier(Offset.zero);
}

/// Puts [child] (a translucent glass surface with its content) between
/// the two sheen layers: shine behind, bright rim on top.
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    required this.radius,
    this.strength = 1,
  });

  final Widget child;
  final double radius;
  final double strength;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: LiquidSheen(
            radius: radius,
            layer: SheenLayer.light,
            strength: strength,
          ),
        ),
        child,
        Positioned.fill(
          child: LiquidSheen(
            radius: radius,
            layer: SheenLayer.rim,
            strength: strength,
          ),
        ),
      ],
    );
  }
}

/// A glass card: [child] is usually a Material filled with
/// [AppColors.glassCard]; the shine shows through that fill. Cards get a
/// quieter shine than the main surfaces (nav bar, About, Sign out), so
/// those stand out.
class LiquidCard extends StatelessWidget {
  const LiquidCard({
    super.key,
    required this.child,
    this.radius = AppRadius.md,
    this.strength = cardStrength,
  });

  /// How strong the shine is on ordinary cards.
  static const cardStrength = 0.4;

  final Widget child;
  final double radius;
  final double strength;

  @override
  Widget build(BuildContext context) =>
      LiquidGlass(radius: radius, strength: strength, child: child);
}

class _SheenPainter extends CustomPainter {
  _SheenPainter(this.radius, this.strength, this.layer, this.tilt)
    : super(repaint: tilt);

  final double radius;
  final double strength;
  final SheenLayer layer;
  final ValueListenable<Offset> tilt;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = tilt.value;
    final rect = (Offset.zero & size).deflate(0.8);
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius - 0.8));
    final white = AppColors.white;

    // Where the light comes from: top left when held upright; it swings
    // with the tilt.
    final light = Alignment(
      (-0.7 - t.dx * 1.8).clamp(-1.0, 1.0),
      (-1.0 + t.dy * 1.5).clamp(-1.0, 1.0),
    );
    final away = Alignment(-light.x, -light.y);

    if (layer == SheenLayer.rim) {
      // Bright where the light hits, a faint echo opposite.
      canvas.drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          // Main surfaces (nav bar, About) get the full, thick edge.
          ..strokeWidth = strength >= 1 ? 2.0 : 1.2
          ..shader = LinearGradient(
            begin: light,
            end: away,
            colors: [
              white.withValues(alpha: strength.clamp(0, 1)),
              white.withValues(alpha: (0.3 * strength).clamp(0, 1)),
              white.withValues(alpha: 0.0),
              white.withValues(alpha: (0.75 * strength).clamp(0, 1)),
            ],
            stops: const [0, 0.35, 0.62, 1],
          ).createShader(rect),
      );
      return;
    }

    canvas.save();
    canvas.clipRRect(shape);
    // A soft diagonal band of shine that slides across as you tilt.
    final c = (0.32 + t.dx * 1.3 - t.dy * 0.5).clamp(0.0, 1.0);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            white.withValues(alpha: 0),
            white.withValues(alpha: (1.0 * strength).clamp(0, 1)),
            white.withValues(alpha: 0),
          ],
          stops: [
            (c - 0.26).clamp(0.0, 1.0),
            c,
            (c + 0.26).clamp(0.0, 1.0),
          ],
        ).createShader(rect),
    );
    // A thin second glint beside the band, like light caught twice.
    final g = (c + 0.34).clamp(0.0, 1.0);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            white.withValues(alpha: 0),
            white.withValues(alpha: (0.7 * strength).clamp(0, 1)),
            white.withValues(alpha: 0),
          ],
          stops: [
            (g - 0.05).clamp(0.0, 1.0),
            g,
            (g + 0.05).clamp(0.0, 1.0),
          ],
        ).createShader(rect),
    );
    // Depth: light pooling under the lit edge, a faint shade at the far
    // edge, like the thickness of real glass.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: light,
          end: away,
          colors: [
            white.withValues(alpha: (0.7 * strength).clamp(0, 1)),
            white.withValues(alpha: 0),
            AppColors.charcoal.withValues(alpha: 0),
            AppColors.charcoal.withValues(alpha: 0.05 * strength),
          ],
          stops: const [0, 0.45, 0.75, 1],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SheenPainter old) =>
      old.radius != radius ||
      old.strength != strength ||
      old.layer != layer ||
      old.tilt != tilt;
}
