import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import 'campaign_milestone_row.dart';

class CampaignTrackerCard extends StatelessWidget {
  final CartProvider cart;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;

  const CampaignTrackerCard({
    super.key,
    required this.cart,
    required this.localization,
    required this.themeProvider,
  });

  @override
  Widget build(BuildContext context) {
    final double subtotal = cart.subtotal;
    final bool isDark = themeProvider.isDarkMode;

    // Milestone 1: 150 TL - SAVE20 Coupon
    final double limit1 = cart.targetSave20;
    final bool unlocked1 = cart.isSave20Unlocked;
    final double progress1 = (subtotal / limit1).clamp(0.0, 1.0);
    final double remaining1 = cart.amountNeededForSave20;

    // Milestone 2: 200 TL - Free Gift Chocolate
    final double limit2 = cart.targetFreeGift;
    final bool unlocked2 = cart.isFreeGiftUnlocked;
    final double progress2 = (subtotal / limit2).clamp(0.0, 1.0);
    final double remaining2 = cart.amountNeededForFreeGift;

    final String couponMsg = unlocked1
        ? localization.translate('goal_coupon_unlocked')
        : localization.translate('goal_coupon_locked').replaceAll('{amount}', remaining1.toStringAsFixed(0));

    final String giftMsg = unlocked2
        ? localization.translate('goal_gift_unlocked')
        : localization.translate('goal_gift_locked').replaceAll('{amount}', remaining2.toStringAsFixed(0));

    final bool isCouponApplied = cart.appliedPromoCode == 'SAVE20';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [Colors.grey.shade900, Colors.grey.shade800]
              : [Colors.teal.shade50.withValues(alpha: 0.4), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.grey.shade800 : Colors.teal.shade100.withValues(alpha: 0.5),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.emoji_events_outlined,
                color: Colors.amber.shade700,
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                localization.translate('campaign_progress_title'),
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: isDark ? Colors.white : Colors.blueGrey.shade900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Milestone 1: SAVE20 Coupon
          CampaignMilestoneRow(
            title: 'SAVE20',
            description: couponMsg,
            progress: progress1,
            unlocked: unlocked1,
            isDark: isDark,
            actionWidget: unlocked1
                ? (isCouponApplied
                    ? Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.teal.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          localization.isTurkish ? 'Uygulandı' : 'Applied',
                          style: GoogleFonts.outfit(
                            color: Colors.teal.shade900,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      )
                    : ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal.shade600,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          cart.applyPromoCode('SAVE20');
                        },
                        child: Text(
                          localization.translate('apply'),
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ))
                : null,
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12.0),
            child: Divider(height: 1, thickness: 0.5),
          ),

          // Milestone 2: Free Gift Chocolate
          CampaignMilestoneRow(
            title: localization.translate('free_gift_chocolate'),
            description: giftMsg,
            progress: progress2,
            unlocked: unlocked2,
            isDark: isDark,
            icon: Icons.card_giftcard,
            progressColor: Colors.purple.shade400,
          ),
        ],
      ),
    );
  }
}
