import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/voice_assistant_provider.dart';
import '../../providers/localization_provider.dart';
import '../../services/voice_command_processor.dart';

class ListeningOverlaySheet extends StatefulWidget {
  const ListeningOverlaySheet({super.key});

  @override
  State<ListeningOverlaySheet> createState() => _ListeningOverlaySheetState();
}

class _ListeningOverlaySheetState extends State<ListeningOverlaySheet> with SingleTickerProviderStateMixin {
  late AnimationController _rippleController;
  Timer? _autoCloseTimer;
  bool _dismissTriggered = false;

  @override
  void initState() {
    super.initState();
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _autoCloseTimer?.cancel();
    _rippleController.dispose();
    super.dispose();
  }

  void _scheduleAutoClose() {
    if (_dismissTriggered) return;
    _autoCloseTimer?.cancel();
    // Yanıtın okunabilmesi için 4 saniye sonra zarifçe kapat
    _autoCloseTimer = Timer(const Duration(milliseconds: 4000), () {
      if (mounted && !_dismissTriggered) {
        _dismissTriggered = true;
        Navigator.of(context).pop();
      }
    });
  }

  void _manualDismiss() {
    if (_dismissTriggered) return;
    _dismissTriggered = true;
    _autoCloseTimer?.cancel();
    Navigator.of(context).pop();
  }

  Widget _buildCommandTip({
    required String text,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF0F766E).withValues(alpha: 0.25)
              : Colors.teal.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark
                ? const Color(0xFF14B8A6).withValues(alpha: 0.4)
                : Colors.teal.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.touch_app_outlined, size: 14, color: Color(0xFF0F766E)),
            const SizedBox(width: 5),
            Text(
              text,
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final assistant = Provider.of<VoiceAssistantProvider>(context);
    final loc = Provider.of<LocalizationProvider>(context, listen: false);
    final isTurkish = loc.isTurkish;

    // Asistan tamamlandığında otomatik kapanmayı zamanla
    if (assistant.isCompleted && !_dismissTriggered) {
      _scheduleAutoClose();
    } else if (assistant.isListening || assistant.isProcessing) {
      _autoCloseTimer?.cancel();
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Duruma göre renkler ve ikonlar
    Color primaryColor = const Color(0xFF0F766E);
    Color pulseColor = const Color(0xFF14B8A6);
    IconData stateIcon = Icons.mic;
    String titleText = isTurkish ? 'Sizi Dinliyorum...' : 'Listening...';
    String subtitleText = isTurkish
        ? 'İstediğiniz ürün adı, adet veya bir soru söyleyin'
        : 'Speak product name, quantity or ask a question';

    if (assistant.isProcessing) {
      primaryColor = const Color(0xFFD97706);
      pulseColor = const Color(0xFFF59E0B);
      stateIcon = Icons.auto_awesome;
      titleText = isTurkish ? 'İşleniyor & Sepet Güncelleniyor...' : 'Processing Command...';
      subtitleText = isTurkish
          ? 'Doğal dil motoru isteğinizi ayrıştırıyor'
          : 'Natural language engine is executing request';
    } else if (assistant.isSpeaking) {
      primaryColor = const Color(0xFF2563EB);
      pulseColor = const Color(0xFF3B82F6);
      stateIcon = Icons.volume_up_rounded;
      titleText = isTurkish ? 'Asistan Yanıtlıyor...' : 'Speaking...';
      subtitleText = isTurkish ? 'Sesli geri bildirim veriliyor' : 'Playing audio response';
    } else if (assistant.isCompleted) {
      primaryColor = const Color(0xFF059669);
      pulseColor = const Color(0xFF10B981);
      stateIcon = Icons.check_circle_rounded;
      titleText = isTurkish ? 'İşlem Başarılı' : 'Done';
      subtitleText = isTurkish ? 'Asistan yanıtı aşağıda gösterildi' : 'Response processed successfully';
    } else if (assistant.state == VoiceAssistantState.error) {
      primaryColor = const Color(0xFFDC2626);
      pulseColor = const Color(0xFFEF4444);
      stateIcon = Icons.error_outline_rounded;
      titleText = isTurkish ? 'Bir Hata Oluştu' : 'Notice';
      subtitleText = assistant.statusMessage.isNotEmpty
          ? assistant.statusMessage
          : (isTurkish ? 'Lütfen mikrofon izinlerinizi kontrol edin' : 'Please check permissions');
    }

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF0B1324).withValues(alpha: 0.92)
                : Colors.white.withValues(alpha: 0.94),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.1)
                  : Colors.black.withValues(alpha: 0.06),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 30,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Üst Kaydırma Çubuğu
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Başlık ve Durum
              Text(
                titleText,
                style: GoogleFonts.outfit(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitleText,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 26),

              // Dalgalanan Merkez Mikrofon / İkon Animasyonu
              Center(
                child: AnimatedBuilder(
                  animation: _rippleController,
                  builder: (context, child) {
                    final isPulsing = assistant.isListening || assistant.isProcessing || assistant.isSpeaking;
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        if (isPulsing) ...[
                          Container(
                            width: 88 + (40 * _rippleController.value),
                            height: 88 + (40 * _rippleController.value),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: pulseColor.withValues(alpha: 0.18 * (1.0 - _rippleController.value)),
                            ),
                          ),
                          Container(
                            width: 88 + (75 * _rippleController.value),
                            height: 88 + (75 * _rippleController.value),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: pulseColor.withValues(alpha: 0.09 * (1.0 - _rippleController.value)),
                            ),
                          ),
                        ],
                        Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [primaryColor, pulseColor],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: primaryColor.withValues(alpha: 0.45),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                if (assistant.isListening) {
                                  assistant.stopListening();
                                } else {
                                  assistant.startListening(context);
                                }
                              },
                              customBorder: const CircleBorder(),
                              child: Icon(
                                stateIcon,
                                size: 38,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),

              // 1. Kullanıcının Söylediği Cümle (Tanınan Metin)
              if (assistant.lastWords.isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? Colors.white12 : Colors.grey.shade200,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.record_voice_over_outlined,
                        size: 20,
                        color: isDark ? Colors.tealAccent : const Color(0xFF0F766E),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '“${assistant.lastWords}”',
                          style: GoogleFonts.outfit(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            fontStyle: FontStyle.italic,
                            color: isDark ? Colors.white : const Color(0xFF1E293B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 2. Asistanın Yanıt Balonu (Cevap Metni)
              if (assistant.assistantReply.isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? [const Color(0xFF0F766E).withValues(alpha: 0.35), const Color(0xFF1E293B)]
                          : [const Color(0xFFE6FFFA), const Color(0xFFF0FDFA)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF14B8A6).withValues(alpha: 0.35),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.auto_awesome, size: 16, color: Color(0xFF0D9488)),
                          const SizedBox(width: 6),
                          Text(
                            isTurkish ? 'Asistan' : 'Assistant',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0D9488),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        assistant.assistantReply,
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 3. Eyleme Konu Olan Ürün Rozetleri (Action Item Chips)
              if (assistant.lastResult != null && assistant.lastResult!.hasItems) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: assistant.lastResult!.items.map((item) {
                    final isAdd = assistant.lastResult!.actionType == VoiceActionType.addItems;
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isAdd
                            ? Colors.green.withValues(alpha: 0.12)
                            : Colors.red.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isAdd ? Colors.green.shade400 : Colors.red.shade400,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isAdd ? Icons.add_shopping_cart : Icons.remove_shopping_cart,
                            size: 14,
                            color: isAdd ? Colors.green.shade700 : Colors.red.shade700,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${isAdd ? '+' : '-'} ${item.quantity}x ${item.product.turkishName}',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isAdd
                                  ? (isDark ? Colors.greenAccent : Colors.green.shade800)
                                  : (isDark ? Colors.redAccent : Colors.red.shade800),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
              ],

              // 4. Hızlı Örnek Komut Çipleri
              Row(
                children: [
                  Text(
                    isTurkish ? 'Hızlı Komutlar:' : 'Quick Commands:',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildCommandTip(
                      text: isTurkish ? '“2 ayran ekle”' : '“add 2 ayran”',
                      isDark: isDark,
                      onTap: () => assistant.processTextCommand(isTurkish ? '2 ayran ekle' : 'add 2 ayran', context),
                    ),
                    _buildCommandTip(
                      text: isTurkish ? '“gofret kaç para?”' : '“how much is wafer?”',
                      isDark: isDark,
                      onTap: () => assistant.processTextCommand(isTurkish ? 'gofret kaç para' : 'how much is wafer', context),
                    ),
                    _buildCommandTip(
                      text: isTurkish ? '“sepetimi oku”' : '“read my cart”',
                      isDark: isDark,
                      onTap: () => assistant.processTextCommand(isTurkish ? 'sepetimi oku' : 'read my cart', context),
                    ),
                    _buildCommandTip(
                      text: isTurkish ? '“indirimde ne var?”' : '“any discounts?”',
                      isDark: isDark,
                      onTap: () => assistant.processTextCommand(isTurkish ? 'indirimde ne var' : 'any discounts', context),
                    ),
                    _buildCommandTip(
                      text: isTurkish ? '“sepeti boşalt”' : '“clear cart”',
                      isDark: isDark,
                      onTap: () => assistant.processTextCommand(isTurkish ? 'sepeti boşalt' : 'clear cart', context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 5. Kapat / Tamam Butonu
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _manualDismiss,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    isTurkish ? 'Kapat' : 'Dismiss',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
