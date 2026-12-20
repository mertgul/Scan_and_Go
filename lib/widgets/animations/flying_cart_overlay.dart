import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_haptics.dart';

/// A delightful micro-interaction overlay that animates an item flying
/// from the scan viewfinder directly into the shopping cart tab badge.
class FlyingCartOverlay {
  static void show(
    BuildContext context, {
    Offset? startOffset,
    Offset? targetOffset,
    Widget? iconOrImage,
    VoidCallback? onComplete,
  }) {
    final overlayState = Overlay.maybeOf(context);
    if (overlayState == null) {
      onComplete?.call();
      return;
    }

    final mediaQuery = MediaQuery.of(context);
    final size = mediaQuery.size;

    // Default start position: center of the scanner viewfinder
    final start = startOffset ?? Offset(size.width / 2, size.height * 0.38);
    // Default destination: Cart tab item on the bottom navigation bar (3rd tab of 4)
    final target = targetOffset ?? Offset(size.width * 0.62, size.height - 50);

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _FlyingItemAnimation(
        startOffset: start,
        targetOffset: target,
        iconOrImage: iconOrImage,
        onAnimationEnd: () {
          entry.remove();
          AppHaptics.buttonTap();
          onComplete?.call();
        },
      ),
    );

    overlayState.insert(entry);
  }
}

class _FlyingItemAnimation extends StatefulWidget {
  final Offset startOffset;
  final Offset targetOffset;
  final Widget? iconOrImage;
  final VoidCallback onAnimationEnd;

  const _FlyingItemAnimation({
    required this.startOffset,
    required this.targetOffset,
    required this.onAnimationEnd,
    this.iconOrImage,
  });

  @override
  State<_FlyingItemAnimation> createState() => _FlyingItemAnimationState();
}

class _FlyingItemAnimationState extends State<_FlyingItemAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _progress;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );

    _progress = CurvedAnimation(
      parent: _controller,
      curve: Curves.fastOutSlowIn,
    );

    _controller.forward().then((_) {
      if (mounted) {
        widget.onAnimationEnd();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = AppColors.primary(isDark);

    return AnimatedBuilder(
      animation: _progress,
      builder: (context, child) {
        final t = _progress.value;

        // Quadratic bezier arc for natural gravity-like toss curve
        final dx = (1 - t) * widget.startOffset.dx + t * widget.targetOffset.dx;
        // Arch upwards slightly in middle:
        final arcHeight = 40.0 * (1 - (2 * (t - 0.5)).abs());
        final dy = ((1 - t) * widget.startOffset.dy + t * widget.targetOffset.dy) - arcHeight;

        // Scale down from 1.0 -> 0.25
        final scale = (1.0 - (t * 0.75)).clamp(0.2, 1.0);
        // Slight rotation: 0 -> -0.3 rad -> 0.1 rad
        final rotation = math.sin(t * math.pi) * -0.25;
        // Fade out slightly near the very end
        final opacity = (1.0 - (t > 0.85 ? (t - 0.85) / 0.15 : 0.0)).clamp(0.0, 1.0);

        return Positioned(
          left: dx - 24,
          top: dy - 24,
          child: IgnorePointer(
            child: Opacity(
              opacity: opacity,
              child: Transform.rotate(
                angle: rotation,
                child: Transform.scale(
                  scale: scale,
                  child: widget.iconOrImage ??
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: primaryColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: primaryColor.withValues(alpha: 0.4),
                              blurRadius: 16,
                              spreadRadius: 2,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.shopping_bag_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
