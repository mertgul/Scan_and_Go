import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/localization_provider.dart';

class ProfileHeader extends StatelessWidget {
  final AuthProvider auth;
  final LocalizationProvider loc;
  final bool isDark;
  final Color primaryColor;
  final Color secondaryTextColor;
  final VoidCallback onEditName;

  const ProfileHeader({
    super.key,
    required this.auth,
    required this.loc,
    required this.isDark,
    required this.primaryColor,
    required this.secondaryTextColor,
    required this.onEditName,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              height: 200,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF0F172A), const Color(0xFF1E293B)]
                      : [const Color(0xFF0F766E), const Color(0xFF14B8A6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(40),
                  bottomRight: Radius.circular(40),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      loc.translate('profile'),
                      style: GoogleFonts.outfit(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    Container(
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle),
                      child: IconButton(
                        icon: const Icon(Icons.info_outline, color: Colors.white),
                        onPressed: () {
                          showAboutDialog(
                            context: context,
                            applicationName: 'Scan & Go Market',
                            applicationVersion: '1.0.0',
                            applicationIcon: const Icon(Icons.shopping_bag_outlined, color: Colors.teal, size: 40),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: -50,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 5))],
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(gradient: LinearGradient(colors: [primaryColor, Colors.lightBlue.shade400]), shape: BoxShape.circle),
                    child: CircleAvatar(
                      radius: 50,
                      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      child: Text(
                        (auth.username ?? 'K').substring(0, 1).toUpperCase(),
                        style: GoogleFonts.outfit(fontSize: 40, fontWeight: FontWeight.bold, color: primaryColor),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 60),
        Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(width: 32),
                Text(
                  auth.username ?? '',
                  style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                ),
                IconButton(
                  icon: Icon(Icons.edit_outlined, size: 20, color: primaryColor),
                  tooltip: loc.isTurkish ? 'Düzenle' : 'Edit',
                  onPressed: onEditName,
                ),
              ],
            ),
            Text(auth.email ?? '', style: GoogleFonts.outfit(color: secondaryTextColor, fontSize: 14)),
          ],
        ),
      ],
    );
  }
}
