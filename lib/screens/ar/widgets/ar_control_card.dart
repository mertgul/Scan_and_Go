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
    if (lower.contains('sağ') || lower.contains('right')) return Icons.turn_right_rounded;
    if (lower.contains('sol') || lower.contains('left')) return Icons.turn_left_rounded;
    if (lower.contains('düz') || lower.contains('straight')) return Icons.arrow_upward_rounded;
    if (lower.contains('geri') || lower.contains('around') || lower.contains('turn back')) return Icons.settings_backup_restore_rounded;
    if (lower.contains('ulaştınız') || lower.contains('arrived')) return Icons.emoji_events_rounded;
    return Icons.qr_code_scanner_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final int totalNodes = arProvider.currentPath.length;
    final int activeIdx = arProvider.activePathIndex;
    final double progress = totalNodes > 1 ? activeIdx / (totalNodes - 1) : 0.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A).withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.teal.shade400.withValues(alpha: 0.4), width: 1.5),
            boxShadow: [BoxShadow(color: Colors.teal.shade500.withValues(alpha: 0.15), blurRadius: 20, spreadRadius: 2)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      AnimatedBuilder(
                        animation: pulseController,
                        builder: (context, child) {
                          final double scale = 0.92 + (pulseController.value * 0.16);
                          return Transform.scale(
                            scale: scale,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(color: Colors.teal.shade500.withValues(alpha: 0.2), shape: BoxShape.circle, border: Border.all(color: Colors.teal.shade400.withValues(alpha: 0.6))),
                              child: Icon(_getDirectionIcon(arProvider.navigationMessage), color: Colors.teal.shade300, size: 20),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 10),
                      Text(loc.translate('direction_label'), style: GoogleFonts.shareTechMono(color: Colors.teal.shade300, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                    ],
                  ),
                  if (arProvider.isCalibrated && totalNodes > 0)
                    Text("${activeIdx + 1} / $totalNodes", style: GoogleFonts.shareTechMono(color: Colors.white54, fontSize: 11)),
                ],
              ),
              const SizedBox(height: 10),
              Text(arProvider.navigationMessage, style: GoogleFonts.outfit(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500, height: 1.4)),
              const SizedBox(height: 14),
              if (arProvider.isCalibrated && totalNodes > 0) ...[
                ClipRRect(borderRadius: BorderRadius.circular(2), child: LinearProgressIndicator(value: progress, backgroundColor: Colors.white10, color: Colors.teal.shade400, minHeight: 4)),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(loc.translate('map_progress'), style: GoogleFonts.outfit(color: Colors.white38, fontSize: 10)),
                    Text(
                      loc.translate('remaining_distance', params: {'distance': arProvider.remainingDistance.toStringAsFixed(1)}),
                      style: GoogleFonts.outfit(color: Colors.teal.shade300, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              Row(
                children: [
                  if (arProvider.isCalibrated)
                    Expanded(
                      flex: 1,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(side: BorderSide(color: Colors.teal.shade500.withValues(alpha: 0.5)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), padding: const EdgeInsets.symmetric(vertical: 12)),
                        onPressed: () => arProvider.resetCalibration(loc.isTurkish),
                        child: const Icon(Icons.refresh, color: Colors.teal, size: 18),
                      ),
                    ),
                  if (arProvider.isCalibrated) const SizedBox(width: 8),
                  if (arProvider.isCalibrated) ...[
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: isAutoWalking ? Colors.amber.shade700 : Colors.teal.shade600, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), padding: const EdgeInsets.symmetric(vertical: 12), elevation: 0),
                        icon: Icon(isAutoWalking ? Icons.pause_circle_filled : Icons.play_circle_filled, size: 20),
                        label: Text(
                          isAutoWalking ? loc.translate('pause') : loc.translate('auto_walk'),
                          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        onPressed: onToggleAutoWalk,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700.withValues(alpha: 0.4), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), side: BorderSide(color: Colors.teal.shade500.withValues(alpha: 0.3)), padding: const EdgeInsets.symmetric(vertical: 12), elevation: 0),
                        icon: const Icon(Icons.directions_walk, size: 18),
                        label: Text(loc.translate('simulate_step'), style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 12)),
                        onPressed: onSimulateStep,
                      ),
                    ),
                  ],
                  if (!arProvider.isCalibrated)
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(loc.translate('back_to_map'), style: GoogleFonts.outfit(color: Colors.teal.shade300, fontWeight: FontWeight.bold)),
                      ),
                    ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }
}
