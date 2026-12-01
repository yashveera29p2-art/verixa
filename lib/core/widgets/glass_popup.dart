import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'aurora_background.dart';
import 'liquid_glass.dart';

/// Shows [builder] as a floating glass panel that appears in the middle of
/// the screen like a growing bubble, and shrinks back into the middle when
/// closed. [origin] is the context of the button that opened it.
///
/// [size] picks the panel's size from the screen size; it is centred.
/// [frost] = 1 is the nav-bar glass; higher values are frostier (more like
/// iOS sheets).
Future<T?> showGlassPopup<T>({
  required BuildContext origin,
  required Size Function(Size screen) size,
  required WidgetBuilder builder,
  double radius = AppSizes.navPillHeight / 2,
  double frost = 1,
  double rimWidth = 1,
  bool dismissible = true,
}) {
  // Pause the falling leaves while the panel is open, so it scrolls smoothly.
  final aurora = AuroraScope.stateOf(origin)?..hold();
  return showGeneralDialog<T>(
    context: origin,
    useRootNavigator: true,
    barrierDismissible: dismissible,
    barrierLabel: 'Close',
    barrierColor: AppColors.charcoal.withValues(alpha: 0.22),
    transitionDuration: AppMotion.bubble,
    pageBuilder: (context, _, _) => const SizedBox.shrink(),
    transitionBuilder: (context, animation, _, _) {
      final screen = MediaQuery.sizeOf(context);
      final panel = size(screen);
      final target = Rect.fromCenter(
        center: screen.center(Offset.zero),
        width: panel.width,
        height: panel.height,
      );
      // Like a bubble appearing from nowhere: a small glass circle fades in
      // at the middle of the screen and grows, with a soft overshoot, into
      // the panel; the content (never stretched) fades in once there's
      // room. Closing shrinks it back into the middle.
      final grow = CurvedAnimation(
        parent: animation,
        curve: AppMotion.bubbleCurve,
        reverseCurve: Curves.easeInCubic,
      );
      final appear = CurvedAnimation(
        parent: animation,
        curve: const Interval(0, 0.22, curve: Curves.easeOut),
        reverseCurve: const Interval(0, 0.3, curve: Curves.easeIn),
      );
      final reveal = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.4, 1, curve: Curves.easeOut),
        reverseCurve: const Interval(0.55, 1, curve: Curves.easeIn),
      );
      // The panel is laid out once at its final size; each frame only
      // moves a rounded clip (and fades the content), so nothing is
      // re-measured while it animates.
      final endLocal = Offset.zero & target.size;
      const seed = 28.0;
      final startLocal = Rect.fromCenter(
        center: endLocal.center,
        width: seed,
        height: seed,
      );
      const startRadius = seed / 2;
      return Stack(
        children: [
          Positioned.fromRect(
            rect: target,
            child: FadeTransition(
              opacity: appear,
              child: AnimatedBuilder(
                animation: grow,
                builder: (context, panel) {
                  final t = grow.value;
                  final shape = RRect.fromRectAndRadius(
                    Rect.lerp(startLocal, endLocal, t)!,
                    Radius.circular(startRadius + (radius - startRadius) * t),
                  );
                  return CustomPaint(
                    foregroundPainter: _RimPainter(shape, rimWidth),
                    child: ClipRRect(
                      clipper: _ShapeClipper(shape),
                      child: panel,
                    ),
                  );
                },
                child: GlassPanel(
                  radius: radius,
                  frost: frost,
                  rimWidth: rimWidth,
                  rich: true,
                  child: RepaintBoundary(
                    child: FadeTransition(
                      opacity: reveal,
                      child: ScaleTransition(
                        scale: Tween(begin: 0.96, end: 1.0).animate(reveal),
                        child: Builder(builder: builder),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  ).whenComplete(() => aurora?.release());
}

/// Clips the popup to the growing bubble shape.
class _ShapeClipper extends CustomClipper<RRect> {
  _ShapeClipper(this.shape);

  final RRect shape;

  @override
  RRect getClip(Size size) => shape;

  @override
  bool shouldReclip(_ShapeClipper old) => old.shape != shape;
}

/// The green rim that follows the growing bubble.
class _RimPainter extends CustomPainter {
  _RimPainter(this.shape, this.width);

  final RRect shape;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      shape.deflate(width / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = AppColors.botanicalGreen,
    );
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.shape != shape || old.width != width;
}

/// Frosted glass surface with a green rim, as used by the nav pill.
///
/// [rich] is the fuller liquid glass (for About): clearer glass with richer
/// colour coming through, a bright inner edge and a stronger moving shine.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = AppSizes.navPillHeight / 2,
    this.frost = 1,
    this.rimWidth = 1,
    this.rich = false,
  });

  final Widget child;
  final double radius;
  final double frost;
  final double rimWidth;
  final bool rich;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final opacity = (AppSizes.glassOpacity * frost).clamp(0.0, 0.9);
    final inset = rimWidth + 1;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(
            color: AppColors.charcoal.withValues(alpha: 0.12),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: GlassBlur(
          // Rich glass blurs a little less (cheaper to scroll over);
          // its clear fill and vivid colour carry the look.
          sigma: AppSizes.glassBlur * (rich ? 0.8 : frost),
          vivid: rich,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: r,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.white.withValues(
                    alpha: AppGlass.fill(opacity + (rich ? 0.10 : 0.14)),
                  ),
                  AppColors.ivory.withValues(
                    alpha: AppGlass.fill(opacity - (rich ? 0.08 : 0)),
                  ),
                ],
              ),
              border: Border.all(
                color: AppColors.botanicalGreen.withValues(
                  alpha: rimWidth > 1.5 ? 1 : 0.8,
                ),
                width: rimWidth,
              ),
            ),
            // The content sizes the panel; the shine sits behind it and
            // the bright edge just inside the green rim.
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                Positioned.fill(
                  child: LiquidSheen(
                    radius: radius,
                    layer: SheenLayer.light,
                    // Gentler behind text, so it stays easy to read.
                    strength: rich ? 0.5 : 0.8,
                  ),
                ),
                Material(type: MaterialType.transparency, child: child),
                Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.all(inset),
                    child: LiquidSheen(
                      radius: radius - inset,
                      layer: SheenLayer.rim,
                      strength: rich ? 1.0 : 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
