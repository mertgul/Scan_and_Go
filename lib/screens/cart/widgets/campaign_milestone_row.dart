import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class CampaignMilestoneRow extends StatelessWidget {
  final String title;
  final String description;
  final double progress;
  final bool unlocked;
  final bool isDark;
  final IconData icon;
  final Color? progressColor;
  final Widget? actionWidget;

  const CampaignMilestoneRow({
    super.key,
    required this.title,
    required this.description,
    required this.progress,
    required this.unlocked,
    required this.isDark,
    this.icon = Icons.percent,
    this.progressColor,
    this.actionWidget,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = progressColor ?? Colors.teal.shade500;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Status indicator badge
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: unlocked
                ? activeColor.withValues(alpha: 0.15)
                : (isDark ? Colors.grey.shade800 : Colors.grey.shade100),
            shape: BoxShape.circle,
          ),
          child: Icon(
            unlocked ? Icons.check_circle : icon,
            color: unlocked ? activeColor : Colors.grey,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),

        // Text & Progress Bar
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: isDark ? Colors.white : Colors.blueGrey.shade800,
                    ),
                  ),
                  actionWidget ?? const SizedBox.shrink(),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 8),
              // Progress Bar
              Stack(
                children: [
                  Container(
                    height: 8,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 500),
                    height: 8,
                    width: (MediaQuery.of(context).size.width - 100) * progress,
                    decoration: BoxDecoration(
                      color: unlocked ? activeColor : activeColor.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: [
                        if (unlocked)
                          BoxShadow(
                            color: activeColor.withValues(alpha: 0.4),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          )
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
