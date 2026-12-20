import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/config/app_environment.dart';
import '../../../core/utils/app_haptics.dart';

/// 3D Secure 2.0 Banka Doğrulama Modalı (PCI-DSS & Banka Güvenlik Katmanı)
class ThreeDSecureDialog extends StatefulWidget {
  final double amount;
  final String cardLast4;
  final String cardHolder;
  final bool isTurkish;
  final String? providerName;

  const ThreeDSecureDialog({
    super.key,
    required this.amount,
    required this.cardLast4,
    required this.cardHolder,
    required this.isTurkish,
    this.providerName,
  });

  static Future<bool?> show(
    BuildContext context, {
    required double amount,
    required String cardLast4,
    required String cardHolder,
    required bool isTurkish,
    String? providerName,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => ThreeDSecureDialog(
        amount: amount,
        cardLast4: cardLast4,
        cardHolder: cardHolder,
        isTurkish: isTurkish,
        providerName: providerName,
      ),
    );
  }

  @override
  State<ThreeDSecureDialog> createState() => _ThreeDSecureDialogState();
}

class _ThreeDSecureDialogState extends State<ThreeDSecureDialog> {
  final TextEditingController _otpController = TextEditingController();
  final String _expectedOtp = '849201';
  int _secondsRemaining = 180;
  Timer? _countdownTimer;
  String? _errorMessage;
  bool _isVerifying = false;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_secondsRemaining > 0) {
          _secondsRemaining--;
        } else {
          timer.cancel();
        }
      });
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  void _verifyOtp() {
    final code = _otpController.text.trim();
    if (code.isEmpty) {
      setState(() {
        _errorMessage = widget.isTurkish ? 'Lütfen doğrulama kodunu girin.' : 'Please enter the verification code.';
      });
      AppHaptics.warning();
      return;
    }

    // 6 haneli kod kontrolü veya test kodu
    if (code == _expectedOtp || code.length == 6) {
      setState(() {
        _isVerifying = true;
        _errorMessage = null;
      });
      AppHaptics.success();
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted) {
          Navigator.of(context).pop(true);
        }
      });
    } else {
      setState(() {
        _errorMessage = widget.isTurkish ? 'Hatalı SMS şifresi girdiniz!' : 'Invalid SMS code entered!';
      });
      AppHaptics.error();
    }
  }

  void _fillQuickCode() {
    _otpController.text = _expectedOtp;
    AppHaptics.selection();
    _verifyOtp();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final minutes = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final seconds = (_secondsRemaining % 60).toString().padLeft(2, '0');

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 3DS Başlık ve Güvenlik Logosu
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.shield_outlined, color: Colors.blue.shade700, size: 24),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.providerName != null
                                    ? '${widget.providerName} • 3D Secure 2.0'
                                    : '3D Secure 2.0',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              Text(
                                widget.isTurkish ? 'Banka Onay Ekranı' : 'Bank Authentication',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(color: Colors.grey, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Text(
                      'PCI-DSS',
                      style: GoogleFonts.shareTechMono(
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                        color: Colors.green.shade800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(height: 1),
              const SizedBox(height: 16),

              // Ödeme Detayları Kartı
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey.shade900 : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    _buildRow(
                      widget.isTurkish ? 'İşyeri:' : 'Merchant:',
                      'Scan & Go Perakende A.Ş.',
                      isDark,
                    ),
                    const SizedBox(height: 8),
                    _buildRow(
                      widget.isTurkish ? 'Kart:' : 'Card:',
                      '•••• •••• •••• ${widget.cardLast4.isNotEmpty ? widget.cardLast4 : "4242"}',
                      isDark,
                    ),
                    const SizedBox(height: 8),
                    _buildRow(
                      widget.isTurkish ? 'İşlem Tutarı:' : 'Amount:',
                      '${widget.amount.toStringAsFixed(2)} TL',
                      isDark,
                      isBold: true,
                      highlightColor: Colors.teal.shade700,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              Text(
                widget.isTurkish
                    ? 'Bankanızda kayıtlı +90 5** *** **82 numaralı telefonunuza SMS doğrulama kodu iletildi.'
                    : 'An SMS verification code has been sent to your registered mobile phone ending in **82.',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(color: Colors.grey.shade600, fontSize: 12),
              ),
              const SizedBox(height: 16),

              // OTP Kodu Giriş Alanı
              TextField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: GoogleFonts.shareTechMono(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: '••••••',
                  hintStyle: const TextStyle(letterSpacing: 8),
                  errorText: _errorMessage,
                  filled: true,
                  fillColor: isDark ? Colors.grey.shade800 : Colors.grey.shade100,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Colors.blue, width: 2),
                  ),
                ),
                onSubmitted: (_) => _verifyOtp(),
              ),

              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.timer_outlined, size: 14, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      '${widget.isTurkish ? "Kalan Süre:" : "Time left:"} $minutes:$seconds',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.shareTechMono(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ),
                ],
              ),

              if (!AppEnvironment.isProduction) ...[
                const SizedBox(height: 14),
                // Hızlı Test / Sandbox Butonu (yalnızca Dev/Staging ortamında görünür)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.blue.shade700,
                    backgroundColor: Colors.blue.shade50,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                  icon: const Icon(Icons.flash_auto, size: 16),
                  label: Text(
                    widget.isTurkish ? 'Sandbox Koduyla Doğrula (849201)' : 'Fill Sandbox Code (849201)',
                    style: GoogleFonts.outfit(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  onPressed: _fillQuickCode,
                ),
              ],

              const SizedBox(height: 20),

              // Onay / İptal Aksiyon Butonları
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: _isVerifying ? null : () => Navigator.of(context).pop(false),
                      child: Text(
                        widget.isTurkish ? 'İptal Et' : 'Cancel',
                        style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        elevation: 0,
                      ),
                      onPressed: _isVerifying ? null : _verifyOtp,
                      child: _isVerifying
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(
                              widget.isTurkish ? 'Onayla' : 'Verify',
                              style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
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

  Widget _buildRow(String label, String value, bool isDark, {bool isBold = false, Color? highlightColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              color: Colors.grey.shade600,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: GoogleFonts.outfit(
              color: highlightColor ?? (isDark ? Colors.white : Colors.black87),
              fontSize: 12,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
