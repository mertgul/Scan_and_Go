import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';

/// A high-performance, token-aware Shimmer component for skeleton loading states.
class AppShimmer extends StatefulWidget {
  final Widget child;
  final bool enabled;
  final bool _useShaderMask;
  final double? _boxWidth;
  final double? _boxHeight;
  final BorderRadius? _boxBorderRadius;

  const AppShimmer({
    super.key,
    required this.child,
    this.enabled = true,
  })  : _useShaderMask = true,
        _boxWidth = null,
        _boxHeight = null,
        _boxBorderRadius = null;

  const AppShimmer._directBox({
    required this.enabled,
    double? width,
    double? height,
    BorderRadius? borderRadius,
  })  : _useShaderMask = false,
        _boxWidth = width,
        _boxHeight = height,
        _boxBorderRadius = borderRadius,
        child = const SizedBox.shrink();

  /// Convenient helper to create a rounded shimmer placeholder box without
  /// relying on ShaderMask (avoids solid-black rendering artifacts on Impeller).
  static Widget box({
    required BuildContext context,
    double? width,
    double? height,
    BorderRadius? borderRadius,
  }) {
    return AppShimmer._directBox(
      enabled: true,
      width: width,
      height: height,
      borderRadius: borderRadius ?? AppDimensions.borderRadiusMd,
    );
  }

  @override
  State<AppShimmer> createState() => _AppShimmerState();
}

class _AppShimmerState extends State<AppShimmer> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.enabled) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(AppShimmer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.enabled && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = AppColors.shimmerBase(isDark);
    final highlightColor = AppColors.shimmerHighlight(isDark);

    if (!widget._useShaderMask) {
      if (!widget.enabled) {
        return Container(
          width: widget._boxWidth,
          height: widget._boxHeight,
          decoration: BoxDecoration(
            color: baseColor,
            borderRadius: widget._boxBorderRadius ?? AppDimensions.borderRadiusMd,
          ),
        );
      }

      return AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final start = (_controller.value * 3.0) - 1.0;
          return Container(
            width: widget._boxWidth,
            height: widget._boxHeight,
            decoration: BoxDecoration(
              borderRadius: widget._boxBorderRadius ?? AppDimensions.borderRadiusMd,
              gradient: LinearGradient(
                begin: Alignment(-1.0 + start, -0.3),
                end: Alignment(1.0 + start, 0.3),
                colors: [baseColor, highlightColor, baseColor],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          );
        },
      );
    }

    if (!widget.enabled) {
      return widget.child;
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            if (bounds.isEmpty || bounds.width <= 0 || bounds.height <= 0) {
              return LinearGradient(colors: [baseColor, baseColor]).createShader(const Rect.fromLTWH(0, 0, 1, 1));
            }
            final double value = _controller.value;
            final double start = (value * 3.0) - 1.0; // from -1.0 to 2.0
            return LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                baseColor,
                highlightColor,
                baseColor,
              ],
              stops: const [0.0, 0.5, 1.0],
              transform: _SlidingGradientTransform(slidePercent: start),
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _SlidingGradientTransform extends GradientTransform {
  final double slidePercent;

  const _SlidingGradientTransform({required this.slidePercent});

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * slidePercent, 0.0, 0.0);
  }
}
