import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Wraps a tab's scrolling page. Once the big page heading has scrolled
/// away, a slim frosted-glass bar with the page [title] slides in at the
/// top, so you always know where you are. Scrolling back up hides it.
class GlassTitleBar extends StatefulWidget {
  const GlassTitleBar({super.key, required this.title, required this.child});

  final String title;

  /// The page's scroll view (ListView, CustomScrollView…).
  final Widget child;

  /// How far to scroll before the bar shows (about the heading's height).
  static const showAfter = 72.0;
  static const height = 48.0;

  @override
  State<GlassTitleBar> createState() => _GlassTitleBarState();
}

class _GlassTitleBarState extends State<GlassTitleBar> {
  bool _shown = false;

  bool _onScroll(ScrollNotification n) {
    // Only the page's own vertical scrolling, not sideways chip rows.
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final shown = n.metrics.pixels > GlassTitleBar.showAfter;
    if (shown != _shown) setState(() => _shown = shown);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Stack(
        children: [
          widget.child,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !_shown,
              child: AnimatedSlide(
                offset: _shown ? Offset.zero : const Offset(0, -0.4),
                duration: AppMotion.medium,
                curve: AppMotion.enter,
                child: AnimatedOpacity(
                  opacity: _shown ? 1 : 0,
                  duration: AppMotion.medium,
                  child: _Bar(title: widget.title),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: GlassBlur(
        sigma: AppSizes.glassBlur * 0.6,
        child: Container(
          height: GlassTitleBar.height,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageGutter,
          ),
          decoration: BoxDecoration(
            color: AppColors.ivory.withValues(alpha: AppGlass.fill(0.55)),
            border: Border(
              bottom: BorderSide(
                color: AppColors.stone.withValues(alpha: 0.8),
                width: AppSizes.borderWidth,
              ),
            ),
          ),
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.headlineMedium.copyWith(fontSize: 19),
          ),
        ),
      ),
    );
  }
}
