import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Glass settings. iPhones (the native app and the web app in Safari) get a
/// richer "liquid glass lite": stronger, more saturated blur, a clearer
/// fill and a light edge shine. Android keeps the calmer frosting.
abstract final class AppGlass {
  static bool get isApple =>
      _preview || defaultTargetPlatform == TargetPlatform.iOS;

  /// Web only: open the app with `?look=ios` to see the iPhone glass on
  /// any browser (for demos and testing).
  static final bool _preview =
      kIsWeb && Uri.base.queryParameters['look'] == 'ios';

  /// Backdrop filter for a glass surface with base blur [sigma].
  /// [vivid] gives any platform the richer, saturated "liquid" look (used
  /// for the always-visible nav bar).
  static ImageFilter filter(double sigma, {bool vivid = false}) {
    final blur = ImageFilter.blur(
      sigmaX: isApple ? sigma * 1.25 : sigma,
      sigmaY: isApple ? sigma * 1.25 : sigma,
    );
    if (!isApple && !vivid) return blur;
    // Like iOS materials: colours behind the glass come through richer.
    return ImageFilter.compose(outer: _saturate, inner: blur);
  }

  /// Web app (iPhone Safari): a live blur over the always-moving leaves is
  /// redrawn every frame and makes Safari lag, so the web version uses
  /// "still glass" instead: a denser translucent fill, the edge shine and
  /// no live blur. Native apps keep the real blur.
  static const bool liveBlur = !kIsWeb;

  /// Fill opacity: clearer glass on iPhone; denser on the web, where there's
  /// no blur behind it.
  static double fill(double base) {
    if (!liveBlur) return (base * 2.1).clamp(0.0, 0.92);
    return isApple ? base * 0.72 : base;
  }

  static const _saturate = ColorFilter.matrix(<double>[
    1.2516, -0.2184, -0.0332, 0, 0, //
    -0.0484, 1.0816, -0.0332, 0, 0, //
    -0.0484, -0.2184, 1.2668, 0, 0, //
    0, 0, 0, 1, 0,
  ]);
}

/// Blurs what's behind [child] like frosted glass (native apps), or just
/// shows [child] on the web where live blur is too slow (see
/// [AppGlass.liveBlur]).
class GlassBlur extends StatelessWidget {
  const GlassBlur({
    super.key,
    required this.sigma,
    required this.child,
    this.vivid = false,
  });

  final double sigma;
  final Widget child;

  /// Richer colours through the glass (see [AppGlass.filter]).
  final bool vivid;

  @override
  Widget build(BuildContext context) {
    if (!AppGlass.liveBlur) return child;
    return BackdropFilter(
      filter: AppGlass.filter(sigma, vivid: vivid),
      child: child,
    );
  }
}
