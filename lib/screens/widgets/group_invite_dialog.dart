import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import '../../providers/localization_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/share_payload_service.dart';
import 'share_qr_dialog.dart';

/// Grup sepeti / ortak liste davet kodunu paylaşan ortak diyalog.
///
/// Kod kopyalama, düz metin paylaşımı ve QR gösterimi sunar.
class GroupInviteDialog extends StatelessWidget {
  final String code;
  final String title;
  final String inviteText;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;

  const GroupInviteDialog({
    super.key,
    required this.code,
    required this.title,
    required this.inviteText,
    required this.localization,
    required this.themeProvider,
  });

  Future<void> _copyCode(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(localization.translate('copied_to_clipboard')),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _showQr(BuildContext context) async {
    final payload = SharePayloadService.encodeGroupInvite(code);
    await showDialog<void>(
      context: context,
      builder: (_) => ShareQrDialog(
        title: title,
        subtitle: localization.translate('group_qr_subtitle'),
        payload: payload,
        shareText: inviteText,
        localization: localization,
        themeProvider: themeProvider,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = themeProvider.isDarkMode;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(title, style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            localization.translate('group_invite_desc'),
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 12.5,
              height: 1.4,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : Colors.teal.shade50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.teal.withValues(alpha: 0.35)),
            ),
            child: SelectableText(
              code,
              textAlign: TextAlign.center,
              style: GoogleFonts.shareTechMono(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: 4,
                color: Colors.teal.shade600,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _copyCode(context),
                  icon: const Icon(Icons.copy, size: 16),
                  label: Text(localization.translate('copy_code')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Share.share(inviteText, subject: title),
                  icon: const Icon(Icons.ios_share, size: 16),
                  label: Text(localization.translate('share')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal.shade600,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              onPressed: () => _showQr(context),
              icon: const Icon(Icons.qr_code_2, size: 17),
              label: Text(localization.translate('share_qr_code')),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(localization.translate('close')),
        ),
      ],
    );
  }
}
