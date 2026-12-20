import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../app_shimmer.dart';

/// Skeleton placeholder for receipt list items in HistoryScreen.
class ReceiptTileSkeleton extends StatelessWidget {
  const ReceiptTileSkeleton({super.key});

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
        borderRadius: AppDimensions.borderRadiusXl,
        border: Border.all(color: borderColor, width: 1),
        boxShadow: isDark ? AppDimensions.cardShadowDark : AppDimensions.cardShadowLight,
      ),
      child: AppShimmer(
        child: Row(
          children: [
            // Lead icon container
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: shimmerBase,
                borderRadius: AppDimensions.borderRadiusMd,
              ),
            ),
            const SizedBox(width: AppDimensions.space16),
            // Middle info lines
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 140,
                    height: 14,
                    decoration: BoxDecoration(
                      color: shimmerBase,
                      borderRadius: AppDimensions.borderRadiusSm,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 90,
                    height: 11,
                    decoration: BoxDecoration(
                      color: shimmerBase,
                      borderRadius: AppDimensions.borderRadiusSm,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 60,
                    height: 10,
                    decoration: BoxDecoration(
                      color: shimmerBase,
                      borderRadius: AppDimensions.borderRadiusSm,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppDimensions.space12),
            // Trailing price & status
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  width: 65,
                  height: 16,
                  decoration: BoxDecoration(
                    color: shimmerBase,
                    borderRadius: AppDimensions.borderRadiusSm,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 45,
                  height: 18,
                  decoration: BoxDecoration(
                    color: shimmerBase,
                    borderRadius: AppDimensions.borderRadiusSm,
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
