import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../app_shimmer.dart';

/// Skeleton placeholder for product cards mimicking real layout to prevent layout shift.
class ProductCardSkeleton extends StatelessWidget {
  final bool isHorizontal;

  const ProductCardSkeleton({super.key, this.isHorizontal = true});

  const ProductCardSkeleton.horizontal({super.key}) : isHorizontal = true;
  const ProductCardSkeleton.grid({super.key}) : isHorizontal = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = AppColors.card(isDark);
    final borderColor = AppColors.border(isDark);
    final shimmerBase = AppColors.shimmerBase(isDark);

    if (isHorizontal) {
      return Container(
        width: 170,
        margin: const EdgeInsets.only(right: 14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: AppDimensions.borderRadiusXl,
          border: Border.all(color: borderColor, width: 1),
          boxShadow: isDark ? AppDimensions.cardShadowDark : AppDimensions.cardShadowLight,
        ),
        child: AppShimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image placeholder
              Container(
                height: 110,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: shimmerBase,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppDimensions.radiusXl),
                    topRight: Radius.circular(AppDimensions.radiusXl),
                  ),
                ),
              ),
              Padding(
                padding: AppDimensions.paddingCard,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Category pill
                    Container(
                      width: 55,
                      height: 10,
                      decoration: BoxDecoration(
                        color: shimmerBase,
                        borderRadius: AppDimensions.borderRadiusSm,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Title line
                    Container(
                      width: double.infinity,
                      height: 14,
                      decoration: BoxDecoration(
                        color: shimmerBase,
                        borderRadius: AppDimensions.borderRadiusSm,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Short line
                    Container(
                      width: 90,
                      height: 12,
                      decoration: BoxDecoration(
                        color: shimmerBase,
                        borderRadius: AppDimensions.borderRadiusSm,
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Price and button row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 60,
                          height: 18,
                          decoration: BoxDecoration(
                            color: shimmerBase,
                            borderRadius: AppDimensions.borderRadiusSm,
                          ),
                        ),
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: shimmerBase,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Grid variant
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppDimensions.borderRadiusXl,
        border: Border.all(color: borderColor, width: 1),
        boxShadow: isDark ? AppDimensions.cardShadowDark : AppDimensions.cardShadowLight,
      ),
      child: AppShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: shimmerBase,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppDimensions.radiusXl),
                    topRight: Radius.circular(AppDimensions.radiusXl),
                  ),
                ),
              ),
            ),
            Padding(
              padding: AppDimensions.paddingCard,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    height: 14,
                    decoration: BoxDecoration(
                      color: shimmerBase,
                      borderRadius: AppDimensions.borderRadiusSm,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 70,
                    height: 16,
                    decoration: BoxDecoration(
                      color: shimmerBase,
                      borderRadius: AppDimensions.borderRadiusSm,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
