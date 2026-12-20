import 'package:flutter/material.dart';

/// Central Design System Dimension, Spacing and Radius Tokens for Scan & Go.
abstract class AppDimensions {
  // --- Corner Radii Values ---
  static const double radiusXs = 4.0;
  static const double radiusSm = 8.0;
  static const double radiusMd = 12.0;
  static const double radiusLg = 16.0;
  static const double radiusXl = 20.0;
  static const double radius2Xl = 24.0;
  static const double radius3Xl = 28.0;
  static const double radiusFull = 999.0;

  // --- Pre-constructed BorderRadius Objects ---
  static final BorderRadius borderRadiusXs = BorderRadius.circular(radiusXs);
  static final BorderRadius borderRadiusSm = BorderRadius.circular(radiusSm);
  static final BorderRadius borderRadiusMd = BorderRadius.circular(radiusMd);
  static final BorderRadius borderRadiusLg = BorderRadius.circular(radiusLg);
  static final BorderRadius borderRadiusXl = BorderRadius.circular(radiusXl);
  static final BorderRadius borderRadius2Xl = BorderRadius.circular(radius2Xl);
  static final BorderRadius borderRadius3Xl = BorderRadius.circular(radius3Xl);
  static final BorderRadius borderRadiusFull = BorderRadius.circular(radiusFull);

  // --- Top Sheet & Modal Radii ---
  static final BorderRadius borderRadiusTopXl = BorderRadius.vertical(top: Radius.circular(radiusXl));
  static final BorderRadius borderRadiusTop2Xl = BorderRadius.vertical(top: Radius.circular(radius2Xl));
  static final BorderRadius borderRadiusTop3Xl = BorderRadius.vertical(top: Radius.circular(radius3Xl));

  // --- Spacing & Padding Values ---
  static const double space2 = 2.0;
  static const double space4 = 4.0;
  static const double space6 = 6.0;
  static const double space8 = 8.0;
  static const double space10 = 10.0;
  static const double space12 = 12.0;
  static const double space16 = 16.0;
  static const double space20 = 20.0;
  static const double space24 = 24.0;
  static const double space32 = 32.0;
  static const double space40 = 40.0;

  // --- Pre-constructed EdgeInsets Objects ---
  static const EdgeInsets paddingAll4 = EdgeInsets.all(space4);
  static const EdgeInsets paddingAll8 = EdgeInsets.all(space8);
  static const EdgeInsets paddingAll12 = EdgeInsets.all(space12);
  static const EdgeInsets paddingAll16 = EdgeInsets.all(space16);
  static const EdgeInsets paddingAll20 = EdgeInsets.all(space20);
  static const EdgeInsets paddingAll24 = EdgeInsets.all(space24);

  static const EdgeInsets paddingH12 = EdgeInsets.symmetric(horizontal: space12);
  static const EdgeInsets paddingH16 = EdgeInsets.symmetric(horizontal: space16);
  static const EdgeInsets paddingH20 = EdgeInsets.symmetric(horizontal: space20);

  static const EdgeInsets paddingV8 = EdgeInsets.symmetric(vertical: space8);
  static const EdgeInsets paddingV12 = EdgeInsets.symmetric(vertical: space12);
  static const EdgeInsets paddingV16 = EdgeInsets.symmetric(vertical: space16);

  static const EdgeInsets paddingCard = EdgeInsets.all(space16);
  static const EdgeInsets paddingDialog = EdgeInsets.all(space20);
  static const EdgeInsets paddingScreen = EdgeInsets.symmetric(horizontal: space16, vertical: space12);

  // --- Icon Sizes ---
  static const double iconXs = 14.0;
  static const double iconSm = 18.0;
  static const double iconMd = 24.0;
  static const double iconLg = 32.0;
  static const double iconXl = 48.0;

  // --- Card & Surface Elevation Shadows ---
  static List<BoxShadow> cardShadowLight = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> cardShadowDark = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.25),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
  ];

  static List<BoxShadow> bottomSheetShadow = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.08),
      blurRadius: 20,
      offset: const Offset(0, -6),
    ),
  ];
}
