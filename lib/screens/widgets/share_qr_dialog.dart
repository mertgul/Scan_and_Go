import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../../providers/localization_provider.dart';
import '../../providers/theme_provider.dart';

/// Paylaşılabilir bir QR kodunu gösteren ortak diyalog.
///
/// QR'ı PNG olarak paylaşma, kodu kopyalama ve düz metin paylaşma seçenekleri
/// sunar. Görsel üretimi için ek paket gerekmez; `RepaintBoundary` kullanılır.
class ShareQrDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final String payload;
  final String shareText;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;

  const ShareQrDialog({
    super.key,
    required this.title,
    required this.subtitle,
    required this.payload,
    required this.shareText,
    required this.localization,
    required this.themeProvider,
  });

  @override
  State<ShareQrDialog> createState() => _ShareQrDialogState();
}

class _ShareQrDialogState extends State<ShareQrDialog> {
  final GlobalKey _qrBoundaryKey = GlobalKey();
  bool _isSharing = false;

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: widget.payload));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(widget.localization.translate('copied_to_clipboard')),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _shareQrImage() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);

    try {
      // Boyama tamamlanana kadar kısa bir bekleme, toImage'ın boş çıkmasını önler.
      await Future<void>.delayed(const Duration(milliseconds: 40));
      final boundary =
          _qrBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final file = XFile.fromData(
        byteData.buffer.asUint8List(),
        name: 'scan_and_go_qr.png',
        mimeType: 'image/png',
      );
      await Share.shareXFiles([file], text: widget.shareText);
    } catch (e) {
      debugPrint('[ShareQrDialog] QR paylaşım hatası: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.localization.translate('share_failed')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.themeProvider.isDarkMode;

    return Dialog(
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: GoogleFonts.outfit(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              widget.subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                height: 1.4,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 16),
            RepaintBoundary(
              key: _qrBoundaryKey,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: QrImageView(
                  data: widget.payload,
                  version: QrVersions.auto,
                  size: 220,
                  backgroundColor: Colors.white,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Color(0xFF0F172A),
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SelectableText(
              widget.payload,
              textAlign: TextAlign.center,
              style: GoogleFonts.shareTechMono(fontSize: 10.5),
              maxLines: 3,
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _copyCode,
                    icon: const Icon(Icons.copy, size: 16),
                    label: Text(widget.localization.translate('copy_code')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal.shade600,
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    onPressed: _isSharing ? null : _shareQrImage,
                    icon: _isSharing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.ios_share, size: 16),
                    label: Text(widget.localization.translate('share')),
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
