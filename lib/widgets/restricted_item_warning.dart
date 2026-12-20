import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/product.dart';
import '../providers/localization_provider.dart';

void showRestrictedItemWarning(
  BuildContext context,
  Product product,
  LocalizationProvider localization,
) {
  if (!product.requiresAgeCheck && !product.hasSecurityTag) return;
  
  final isTr = localization.isTurkish;
  String message = '';
  
  if (product.requiresAgeCheck && product.hasSecurityTag) {
    message = isTr 
      ? '⚠️ Yaş Sınırı (18+) & Güvenlik Alarmı: Çıkışta görevli onayı gerekecektir.'
      : '⚠️ Age Check (18+) & Security Tag: Staff approval required at exit.';
  } else if (product.requiresAgeCheck) {
    message = isTr 
      ? '⚠️ Yaş Sınırı (18+): Çıkışta görevli kimlik kontrolü gerekecektir.'
      : '⚠️ Age Check (18+): Staff ID check required at exit.';
  } else {
    message = isTr 
      ? '⚠️ Güvenlik Etiketi (Alarm): Çıkışta görevlinin alarmı sökmesi gerekecektir.'
      : '⚠️ Security Tag (Alarm): Staff must remove the alarm at exit.';
  }

  ScaffoldMessenger.of(context).clearSnackBars();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      backgroundColor: Colors.amber.shade900,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Row(
        children: [
          const Icon(Icons.security, color: Colors.white),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
            ),
          ),
        ],
      ),
      duration: const Duration(seconds: 4),
    ),
  );
}
