import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// A strip of frosted glass behind the phone's status bar (clock, battery),
/// so page content blurs softly as it scrolls underneath instead of
/// colliding with the icons. Put it last in a Stack over the page.
class GlassStatusBar extends StatelessWidget {
  const GlassStatusBar({super.key});

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.paddingOf(context).top;
    if (height == 0) return const SizedBox.shrink();
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: height,
      child: IgnorePointer(
        child: ClipRect(
          child: GlassBlur(
            sigma: AppSizes.glassBlur * 0.6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.ivory.withValues(alpha: AppGlass.fill(0.55)),
                    AppColors.ivory.withValues(alpha: AppGlass.fill(0.25)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
