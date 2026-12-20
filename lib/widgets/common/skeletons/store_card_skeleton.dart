import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../app_shimmer.dart';

/// Skeleton placeholder for store cards in StoreSelectionScreen.
class StoreCardSkeleton extends StatelessWidget {
  const StoreCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = AppColors.card(isDark);
    final borderColor = AppColors.border(isDark);
    final shimmerBase = AppColors.shimmerBase(isDark);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: AppDimensions.paddingCard,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppDimensions.borderRadiusLg,
        border: Border.all(color: borderColor, width: 1),
        boxShadow: isDark ? AppDimensions.cardShadowDark : AppDimensions.cardShadowLight,
      ),
      child: AppShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title and distance pill row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 150,
                  height: 18,
                  decoration: BoxDecoration(
                    color: shimmerBase,
                    borderRadius: AppDimensions.borderRadiusSm,
                  ),
                ),
                Container(
                  width: 65,
                  height: 20,
                  decoration: BoxDecoration(
                    color: shimmerBase,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Address line
            Container(
              width: double.infinity,
              height: 13,
              decoration: BoxDecoration(
                color: shimmerBase,
                borderRadius: AppDimensions.borderRadiusSm,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: 180,
              height: 13,
              decoration: BoxDecoration(
                color: shimmerBase,
                borderRadius: AppDimensions.borderRadiusSm,
              ),
            ),
            const SizedBox(height: 16),
            // Action button bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 90,
                  height: 32,
                  decoration: BoxDecoration(
                    color: shimmerBase,
                    borderRadius: AppDimensions.borderRadiusMd,
                  ),
                ),
                Container(
                  width: 120,
                  height: 36,
                  decoration: BoxDecoration(
                    color: shimmerBase,
                    borderRadius: AppDimensions.borderRadiusMd,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
