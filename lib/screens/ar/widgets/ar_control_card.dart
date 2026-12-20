import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../providers/ar_navigation_provider.dart';
import '../../../providers/localization_provider.dart';

class ArControlCard extends StatelessWidget {
  final ArNavigationProvider arProvider;
  final LocalizationProvider loc;
  final AnimationController pulseController;
  final bool isAutoWalking;
  final VoidCallback onToggleAutoWalk;
  final VoidCallback onSimulateStep;

  const ArControlCard({
    super.key,
    required this.arProvider,
    required this.loc,
    required this.pulseController,
    required this.isAutoWalking,
    required this.onToggleAutoWalk,
    required this.onSimulateStep,
  });

  IconData _getDirectionIcon(String msg) {
    final lower = msg.toLowerCase();
    if (lower.contains('sağ') || lower.contains('right')) {
      return Icons.turn_right_rounded;
    }
    if (lower.contains('sol') || lower.contains('left')) {
      return Icons.turn_left_rounded;
    }
    if (lower.contains('düz') || lower.contains('straight')) {
      return Icons.arrow_upward_rounded;
    }
    if (lower.contains('geri') ||
        lower.contains('around') ||
        lower.contains('turn back')) {
      return Icons.settings_backup_restore_rounded;
    }
    if (lower.contains('ulaştınız') || lower.contains('arrived')) {
      return Icons.emoji_events_rounded;
    }
    return Icons.qr_code_scanner_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final int totalNodes = arProvider.currentPath.length;
    final int activeIdx = arProvider.activePathIndex;
    final double progress =
        totalNodes > 1 ? activeIdx / (totalNodes - 1) : 0.0;
    final product = arProvider.targetProduct;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A).withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.tealAccent.shade400.withValues(alpha: 0.42),
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AnimatedBuilder(
                    animation: pulseController,
                    builder: (context, child) {
                      final double scale = 0.94 + (pulseController.value * 0.12);
                      return Transform.scale(
                        scale: scale,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.teal.shade500.withValues(alpha: 0.22),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.tealAccent.shade200
                                  .withValues(alpha: 0.65),
                            ),
                          ),
                          child: Icon(
                            _getDirectionIcon(arProvider.navigationMessage),
                            color: Colors.tealAccent.shade200,
                            size: 19,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      loc.translate('direction_label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.shareTechMono(
                        color: Colors.tealAccent.shade200,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  if (product != null) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          "${loc.isTurkish ? product.turkishName : product.name} • ${product.price.toStringAsFixed(2)} TL",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (arProvider.isCalibrated && totalNodes > 0) ...[
                    const SizedBox(width: 8),
                    Text(
                      "${activeIdx + 1}/$totalNodes",
                      style: GoogleFonts.shareTechMono(
                        color: Colors.white60,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(
                arProvider.navigationMessage,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 12),
              if (arProvider.isCalibrated && totalNodes > 0) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: Colors.white12,
                    color: Colors.tealAccent.shade400,
                    minHeight: 4,
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        loc.translate('map_progress'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: Colors.white54,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        loc.translate(
                          'remaining_distance',
                          params: {
                            'distance':
                                arProvider.remainingDistance.toStringAsFixed(1),
                          },
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: GoogleFonts.outfit(
                          color: Colors.tealAccent.shade200,
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  if (arProvider.isCalibrated) ...[
                    SizedBox(
                      width: 46,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          side: BorderSide(
                            color: Colors.teal.shade400.withValues(alpha: 0.55),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () =>
                            arProvider.resetCalibration(loc.isTurkish),
                        child: const Icon(
                          Icons.refresh,
                          color: Colors.tealAccent,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          backgroundColor: isAutoWalking
                              ? Colors.amber.shade700
                              : const Color(0xFF0D9488),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 12,
                          ),
                          elevation: 0,
                        ),
                        onPressed: onToggleAutoWalk,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isAutoWalking
                                  ? Icons.pause_circle_filled
                                  : Icons.play_circle_filled,
                              size: 17,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  isAutoWalking
                                      ? loc.translate('pause')
                                      : loc.translate('auto_walk'),
                                  maxLines: 1,
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          backgroundColor:
                              Colors.teal.shade700.withValues(alpha: 0.45),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          side: BorderSide(
                            color: Colors.teal.shade400.withValues(alpha: 0.35),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 12,
                          ),
                          elevation: 0,
                        ),
                        onPressed: onSimulateStep,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.directions_walk, size: 17),
                            const SizedBox(width: 5),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  loc.translate('simulate_step'),
                                  maxLines: 1,
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (!arProvider.isCalibrated)
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          loc.translate('back_to_map'),
                          style: GoogleFonts.outfit(
                            color: Colors.tealAccent.shade200,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
