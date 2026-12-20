import 'package:flutter/material.dart';

class LaserScannerLine extends StatelessWidget {
  final Animation<double> laserAnimation;

  const LaserScannerLine({
    super.key,
    required this.laserAnimation,
  });

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final double screenHeight = MediaQuery.of(context).size.height;
    final double cutOutSize = screenWidth * 0.7;
    final double verticalPadding = (screenHeight * 0.6 - cutOutSize) / 2;
    final double horizontalPadding = (screenWidth - cutOutSize) / 2 + 10;

    return AnimatedBuilder(
      animation: laserAnimation,
      child: ExcludeSemantics(
        child: Container(
          height: 3,
          decoration: BoxDecoration(
            color: Colors.tealAccent,
            boxShadow: [
              BoxShadow(
                color: Colors.teal.withValues(alpha: 0.8),
                blurRadius: 10,
                spreadRadius: 2,
              ),
            ],
          ),
        ),
      ),
      builder: (context, staticChild) {
        final double laserTop = verticalPadding + (cutOutSize * laserAnimation.value);

        return Positioned(
          top: laserTop,
          left: horizontalPadding,
          right: horizontalPadding,
          child: staticChild!,
        );
      },
    );
  }
}
