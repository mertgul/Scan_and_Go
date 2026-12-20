import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../models/receipt.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../services/gate_security_token_service.dart';
import '../../../services/server_checkout_service.dart';
import '../../../core/utils/app_haptics.dart';

class DynamicExitCard extends StatefulWidget {
  final Receipt receipt;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;
  final String auditStatus;
  final String currentQrData;
  final bool isExpired;

  const DynamicExitCard({
    super.key,
    required this.receipt,
    required this.localization,
    required this.themeProvider,
    required this.auditStatus,
    required this.currentQrData,
    required this.isExpired,
  });

  @override
  State<DynamicExitCard> createState() => _DynamicExitCardState();
}

class _DynamicExitCardState extends State<DynamicExitCard> with SingleTickerProviderStateMixin {
  Timer? _countdownTimer;
  int _remainingSeconds = 120;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _previousApprovedState = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _initCountdown();
    _checkApprovedHaptic(widget.auditStatus);
  }

  @override
  void didUpdateWidget(covariant DynamicExitCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentQrData != widget.currentQrData) {
      _initCountdown();
    }
    if (oldWidget.auditStatus != widget.auditStatus) {
      _checkApprovedHaptic(widget.auditStatus);
    }
  }

  void _checkApprovedHaptic(String status) {
    if (status == 'approved' && !_previousApprovedState) {
      _previousApprovedState = true;
      AppHaptics.success();
    }
  }

  void _initCountdown() {
    _countdownTimer?.cancel();
    final expiryTimestamp = GateSecurityTokenService.extractExpiryTimestamp(widget.currentQrData);
    if (expiryTimestamp != null) {
      final diffSeconds = ((expiryTimestamp - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
      _remainingSeconds = diffSeconds > 0 ? diffSeconds : 0;
    } else {
      _remainingSeconds = 120;
    }

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_remainingSeconds > 0) {
          _remainingSeconds--;
          if (_remainingSeconds == 15) {
            AppHaptics.warning();
          }
        } else {
          timer.cancel();
        }
      });
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _regenerateExitQr(BuildContext context, String currentStatus) async {
    // Turnike geçiş QR yenilemesi yalnızca sunucu (Cloud Functions) tarafından yapılır;
    // istemci tarafında sahte QR üretilmesine izin verilmez.
    final newQrData = await ServerCheckoutService.renewGateToken(receiptId: widget.receipt.id);

    if (!context.mounted) return;

    if (newQrData.isEmpty) {
      AppHaptics.warning();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.localization.isTurkish
                ? 'Sunucuya ulaşılamadığı için çıkış QR kodu yenilenemedi. İnternet bağlantınızı kontrol edin.'
                : 'Could not renew exit QR code. Please check your internet connection.',
            style: GoogleFonts.outfit(),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    AppHaptics.selection();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.localization.isTurkish
              ? 'Geçiş QR kodu başarıyla yenilendi!'
              : 'Gate QR code renewed successfully!',
          style: GoogleFonts.outfit(),
        ),
        backgroundColor: Colors.teal.shade700,
      ),
    );
  }

  Color _getPulseRingColor() {
    if (_remainingSeconds <= 0) return Colors.red.shade400;
    if (_remainingSeconds <= 25) return Colors.redAccent.shade400;
    if (_remainingSeconds <= 50) return Colors.amber.shade600;
    return const Color(0xFF10B981); // Emerald Green
  }

  String _formatRemainingTime() {
    final minutes = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.themeProvider.isDarkMode;
    final cardColor = isDark ? Colors.grey.shade900 : Colors.white;
    final borderColor = isDark ? Colors.grey.shade800 : Colors.grey.shade200;
    final isEffectivelyExpired = widget.isExpired || _remainingSeconds <= 0;
    final ringColor = _getPulseRingColor();

    if (widget.auditStatus == 'pending') {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.orange.shade500, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.orange.withValues(alpha: 0.12),
              blurRadius: 18,
            )
          ],
        ),
        child: Column(
          children: [
            Icon(Icons.gpp_maybe, color: Colors.orange.shade600, size: 48),
            const SizedBox(height: 12),
            Text(
              widget.localization.isTurkish ? 'Güvenlik Kontrolü Gerekli' : 'Security Check Required',
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.orange.shade700),
            ),
            const SizedBox(height: 6),
            Text(
              widget.localization.isTurkish
                  ? 'Sistem rastgele bir sepet denetimi tetikledi. Lütfen turnikedeki görevliye bu kodu okutun.'
                  : 'System triggered a random basket audit. Please show this QR code to the staff member.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 20),
            Semantics(
              label: widget.localization.isTurkish
                  ? 'Güvenlik denetimi geçiş QR kodu. Turnikedeki görevliye gösterin.'
                  : 'Security audit exit QR code. Present to store staff at the turnstile.',
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: QrImageView(
                  data: widget.currentQrData,
                  version: QrVersions.auto,
                  size: 180.0,
                  eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
                  dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Colors.black),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (widget.auditStatus == 'rejected') {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.red.shade500, width: 2),
        ),
        child: Column(
          children: [
            Icon(Icons.error_outline, color: Colors.red.shade600, size: 48),
            const SizedBox(height: 12),
            Text(
              widget.localization.isTurkish ? 'Uyuşmazlık Tespit Edildi' : 'Discrepancy Detected',
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.red.shade700),
            ),
            const SizedBox(height: 8),
            Text(
              widget.localization.isTurkish
                  ? 'Sepetiniz doğrulanırken bir uyuşmazlık tespit edildi. Lütfen çıkıştaki görevliyle irtibata geçin.'
                  : 'A discrepancy was detected while verifying your basket. Please contact exit staff.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(color: Colors.grey, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: widget.auditStatus == 'approved' ? Colors.green.shade500 : borderColor,
          width: widget.auditStatus == 'approved' ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: ringColor.withValues(alpha: isEffectivelyExpired ? 0.02 : 0.08),
            blurRadius: 20,
            spreadRadius: 2,
          )
        ],
      ),
      child: Column(
        children: [
          // Turnike Optik Donanım Bilgi Şeridi
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade800 : Colors.teal.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.brightness_high, size: 16, color: isDark ? Colors.amber : Colors.teal.shade800),
                const SizedBox(width: 6),
                Text(
                  widget.localization.isTurkish
                      ? 'Turnike Okuma Modu • Parlaklık Optimize'
                      : 'Turnstile Mode • Brightness Optimized',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.grey.shade300 : Colors.teal.shade900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Icon(
            widget.auditStatus == 'approved' ? Icons.check_circle_outline : Icons.qr_code_scanner,
            color: widget.auditStatus == 'approved' ? Colors.green.shade600 : ringColor,
            size: 40,
          ),
          const SizedBox(height: 10),
          Text(
            widget.auditStatus == 'approved'
                ? (widget.localization.isTurkish ? 'Turnike Geçişi Onaylandı!' : 'Gate Exit Approved!')
                : widget.localization.translate('exit_code'),
            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          const SizedBox(height: 6),
          Text(
            isEffectivelyExpired
                ? (widget.localization.isTurkish ? 'QR Kodun süresi doldu! Geçiş için lütfen yenileyin.' : 'QR Code has expired! Please renew to pass.')
                : widget.localization.translate('exit_hint'),
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(color: isEffectivelyExpired ? Colors.redAccent : Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 18),

          // Canlı Nabız Geri Sayım ve QR Çerçevesi (Radial Countdown & Pulse Frame)
          ScaleTransition(
            scale: isEffectivelyExpired ? const AlwaysStoppedAnimation(1.0) : _pulseAnimation,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Arka Plan Nabız Halkası
                if (!isEffectivelyExpired)
                  Container(
                    width: 224,
                    height: 224,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: ringColor.withValues(alpha: 0.35),
                        width: 3.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: ringColor.withValues(alpha: 0.22),
                          blurRadius: 18,
                          spreadRadius: 3,
                        ),
                      ],
                    ),
                  ),

                // Beyaz Arka Plan ve QR Kodu
                Opacity(
                  opacity: isEffectivelyExpired ? 0.22 : 1.0,
                  child: Semantics(
                    label: widget.localization.isTurkish
                        ? (isEffectivelyExpired ? 'Çıkış turnike QR kodu. Süresi doldu, lütfen yenileyin.' : 'Çıkış turnike QR kodu. Turnike okuyucusuna okutun.')
                        : (isEffectivelyExpired ? 'Exit turnstile QR code. Expired, please renew.' : 'Exit turnstile QR code. Scan at the gate turnstile.'),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: QrImageView(
                        data: widget.currentQrData,
                        version: QrVersions.auto,
                        size: 175.0,
                        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
                        dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Colors.black),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Canlı Sayaç Rozeti
          if (!isEffectivelyExpired)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: ringColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: ringColor.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.timer_outlined, size: 16, color: ringColor),
                  const SizedBox(width: 6),
                  Text(
                    '${widget.localization.isTurkish ? "Kalan Süre:" : "Time Left:"} ${_formatRemainingTime()}',
                    style: GoogleFonts.shareTechMono(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: ringColor,
                    ),
                  ),
                ],
              ),
            ),

          if (isEffectivelyExpired) ...[
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: Semantics(
                button: true,
                label: widget.localization.isTurkish ? 'Süresi dolan QR kodu yenile' : 'Renew expired QR code',
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal.shade600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 2,
                  ),
                  icon: const Icon(Icons.refresh),
                  label: Text(
                    widget.localization.isTurkish ? 'QR Kodu Yenile' : 'Renew QR Code',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  onPressed: () => _regenerateExitQr(context, widget.auditStatus),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
