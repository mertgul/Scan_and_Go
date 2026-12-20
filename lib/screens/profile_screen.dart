import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/localization_provider.dart';
import '../providers/shared_cart_provider.dart';
import '../providers/shared_list_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/currency_provider.dart';
import '../services/biometric_service.dart';
import '../services/payment_gateway_config_service.dart';
import 'history_screen.dart';
import 'favorites/favorites_screen.dart';
import 'profile/widgets/profile_header.dart';
import 'profile/widgets/change_password_dialog.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _showEditNameDialog(BuildContext context, AuthProvider auth, LocalizationProvider loc) {
    final controller = TextEditingController(text: auth.username);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(loc.isTurkish ? 'İsim Güncelle' : 'Update Name', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: TextField(
            controller: controller,
            decoration: InputDecoration(hintText: loc.isTurkish ? 'Ad Soyad' : 'Name', prefixIcon: const Icon(Icons.person_outline)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(loc.translate('cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: () {
              auth.updateProfileName(controller.text);
              Navigator.pop(ctx);
            },
            child: Text(loc.isTurkish ? 'Kaydet' : 'Save'),
          ),
        ],
      ),
    ).then((_) => controller.dispose());
  }

  void _showLoadBalanceDialog(BuildContext context, AuthProvider auth, LocalizationProvider loc) {
    final controller = TextEditingController();
    final enabledPsps = PaymentGatewayConfigService.instance.enabledCardProviders;
    var selectedPsp = PaymentGatewayConfigService.instance.resolveInitialProvider();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(loc.isTurkish ? 'Bakiye Yükle' : 'Load Balance', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(hintText: loc.isTurkish ? 'Miktar (TL)' : 'Amount (TL)', prefixIcon: const Icon(Icons.wallet_giftcard)),
                ),
                if (enabledPsps.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    loc.isTurkish ? 'Ödeme Sağlayıcısı:' : 'Payment Provider:',
                    style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: enabledPsps.map((psp) {
                      final active = psp.type == selectedPsp;
                      return ChoiceChip(
                        label: Text(psp.type.displayName),
                        selected: active,
                        onSelected: (_) => setDialogState(() => selectedPsp = psp.type),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(loc.translate('cancel'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              onPressed: () async {
                final val = double.tryParse(controller.text.replaceAll(',', '.'));
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(ctx);
                if (val == null || val <= 0) {
                  messenger.showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.redAccent,
                      content: Text(loc.isTurkish ? 'Geçerli bir tutar giriniz.' : 'Please enter a valid amount.'),
                    ),
                  );
                  return;
                }
                final ok = await auth.addBalance(val, providerId: selectedPsp.id);
                if (!context.mounted) return;
                messenger.showSnackBar(
                  SnackBar(
                    backgroundColor: ok ? Colors.teal.shade700 : Colors.redAccent,
                    content: Text(
                      ok
                          ? (loc.isTurkish ? 'Bakiye başarıyla yüklendi.' : 'Balance topped up successfully.')
                          : (auth.lastWalletError ??
                              (loc.isTurkish ? 'Bakiye yüklenemedi.' : 'Wallet top-up failed.')),
                    ),
                  ),
                );
              },
              child: Text(loc.isTurkish ? 'Yükle' : 'Load'),
            ),
          ],
        ),
      ),
    ).then((_) => controller.dispose());
  }

  void _showChangePasswordDialog(BuildContext context, AuthProvider auth, LocalizationProvider loc) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => ChangePasswordDialog(loc: loc, auth: auth),
    );
  }

  void _showMockBiometricDialog(BuildContext context, AuthProvider auth, LocalizationProvider loc) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.fingerprint, color: Colors.teal),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                loc.isTurkish ? 'Simüle Biyometri' : 'Simulated Biometric', 
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Text(
            loc.isTurkish
                ? 'Biyometrik donanım bulunamadı (Test Cihazı / Emülatör). Test amacıyla cüzdan ödemelerinde şifre/biyometri simülasyonunu etkinleştirmek istiyor musunuz?'
                : 'Biometric hardware not detected (Emulator/Test Device). Do you want to enable simulated wallet biometric protection for testing?',
            style: GoogleFonts.outfit(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(loc.translate('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: () async {
              Navigator.pop(ctx);
              await auth.setBiometricsEnabled(true);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(loc.isTurkish ? 'Simüle biyometrik koruma aktif edildi!' : 'Simulated biometric protection enabled!')),
                );
              }
            },
            child: Text(loc.isTurkish ? 'Etkinleştir' : 'Enable'),
          ),
        ],
      ),
    );
  }

  void _showLanguageSelectionSheet(BuildContext context, LocalizationProvider loc, Color primaryColor) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        final Map<String, Map<String, String>> langs = {
          'tr': {'name': 'Türkçe', 'flag': '🇹🇷'},
          'en': {'name': 'English', 'flag': '🇬🇧'},
          'de': {'name': 'Deutsch', 'flag': '🇩🇪'},
          'es': {'name': 'Español', 'flag': '🇪🇸'},
        };
        return Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                loc.isTurkish ? 'Dil Seçin' : 'Select Language',
                style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              ...langs.entries.map((entry) {
                final isSelected = loc.locale == entry.key;
                return ListTile(
                  leading: Text(entry.value['flag']!, style: const TextStyle(fontSize: 24)),
                  title: Text(entry.value['name']!, style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
                  trailing: isSelected ? Icon(Icons.check_circle, color: primaryColor) : null,
                  onTap: () {
                    loc.setLanguage(entry.key);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  void _showCurrencySelectionSheet(BuildContext context, CurrencyProvider currency, LocalizationProvider loc, Color primaryColor) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        final Map<String, String> currencies = {
          'TRY': loc.isTurkish ? 'Türk Lirası (₺)' : 'Turkish Lira (₺)',
          'USD': loc.isTurkish ? 'Amerikan Doları (\$)' : 'US Dollar (\$)',
          'EUR': loc.isTurkish ? 'Euro (€)' : 'Euro (€)',
          'GBP': loc.isTurkish ? 'İngiliz Sterlini (£)' : 'British Pound (£)',
        };
        return Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                loc.isTurkish ? 'Para Birimi Seçin' : 'Select Currency',
                style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              ...currencies.entries.map((entry) {
                final isSelected = currency.selectedCurrency == entry.key;
                return ListTile(
                  title: Text(entry.value, style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
                  trailing: isSelected ? Icon(Icons.check_circle, color: primaryColor) : null,
                  onTap: () {
                    currency.setCurrency(entry.key);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final loc = Provider.of<LocalizationProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final currencyProvider = Provider.of<CurrencyProvider>(context);
    final isDark = themeProvider.isDarkMode;

    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final primaryColor = isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E);
    final secondaryTextColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      body: SingleChildScrollView(
        child: Column(
          children: [
            ProfileHeader(
              auth: auth,
              loc: loc,
              isDark: isDark,
              primaryColor: primaryColor,
              secondaryTextColor: secondaryTextColor,
              onEditName: () => _showEditNameDialog(context, auth, loc),
            ),
            const SizedBox(height: 25),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Container(
                width: double.infinity,
                height: 180,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark ? [const Color(0xFF0F766E), const Color(0xFF111827)] : [const Color(0xFF0F766E), const Color(0xFF1E293B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [BoxShadow(color: primaryColor.withValues(alpha: 0.3), blurRadius: 15, offset: const Offset(0, 8))],
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -30,
                      top: -30,
                      child: Container(width: 150, height: 150, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.04), shape: BoxShape.circle)),
                    ),
                    Positioned(
                      left: -20,
                      bottom: -20,
                      child: Container(width: 100, height: 100, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.03), shape: BoxShape.circle)),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('SCAN & GO PASS', style: GoogleFonts.outfit(color: Colors.white60, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                                  const SizedBox(height: 4),
                                  Text(loc.isTurkish ? 'Dijital Cüzdanım' : 'My Digital Wallet', style: GoogleFonts.outfit(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w500)),
                                ],
                              ),
                              const Icon(Icons.nfc_outlined, color: Colors.white70, size: 24),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(loc.isTurkish ? 'Cüzdan Bakiyesi' : 'Wallet Balance', style: GoogleFonts.outfit(color: Colors.white70, fontSize: 11)),
                                        const SizedBox(height: 4),
                                        Text(currencyProvider.format(auth.balance), style: GoogleFonts.shareTechMono(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                    const SizedBox(width: 16),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(loc.isTurkish ? 'Puanlarım' : 'Points', style: GoogleFonts.outfit(color: Colors.white70, fontSize: 11)),
                                        const SizedBox(height: 4),
                                        Text('${auth.loyaltyPoints}', style: GoogleFonts.shareTechMono(color: Colors.amberAccent, fontSize: 20, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                                  foregroundColor: Colors.white,
                                  shadowColor: Colors.transparent,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.white.withValues(alpha: 0.25))),
                                ),
                                icon: const Icon(Icons.add_circle_outline, size: 16),
                                label: Text(loc.isTurkish ? 'Bakiye Ekle' : 'Add Cash', style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.bold)),
                                onPressed: () => _showLoadBalanceDialog(context, auth, loc),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 25),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionHeader(loc.isTurkish ? 'HESAP VE GÜVENLİK' : 'ACCOUNT & SECURITY'),
                  Card(
                    color: cardColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    elevation: 0,
                    child: Column(
                      children: [
                        _buildSettingsTile(icon: Icons.vpn_key_outlined, iconColor: Colors.amber.shade700, title: loc.isTurkish ? 'Şifre Değiştir' : 'Change Password', subtitle: loc.isTurkish ? 'Hesap şifrenizi güncelleyin' : 'Update your account password', onTap: () => _showChangePasswordDialog(context, auth, loc)),
                        const Divider(height: 1, indent: 55),
                        _buildSettingsTile(icon: Icons.favorite_border, iconColor: Colors.redAccent, title: loc.translate('favorites'), subtitle: loc.translate('favorites_desc'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (ctx) => const FavoritesScreen()))),
                        const Divider(height: 1, indent: 55),
                        _buildSettingsTile(icon: Icons.history_outlined, iconColor: Colors.blue, title: loc.isTurkish ? 'Geçmiş Siparişlerim' : 'Past Orders', subtitle: loc.isTurkish ? 'Önceki alışveriş fişlerini görüntüle' : 'View past purchase receipts', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (ctx) => const HistoryScreen()))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildSectionHeader(loc.isTurkish ? 'TERCİHLER' : 'PREFERENCES'),
                  Card(
                    color: cardColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    elevation: 0,
                    child: Column(
                      children: [
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.purple.withValues(alpha: 0.1), shape: BoxShape.circle), child: const Icon(Icons.dark_mode_outlined, color: Colors.purple)),
                          title: Text(loc.isTurkish ? 'Karanlık Tema' : 'Dark Mode', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15)),
                          subtitle: Text(loc.isTurkish ? 'Koyu arayüz temasını etkinleştir' : 'Toggle application dark layout', style: GoogleFonts.outfit(color: Colors.grey, fontSize: 12)),
                          trailing: Switch.adaptive(activeThumbColor: primaryColor, value: isDark, onChanged: (_) => themeProvider.toggleTheme()),
                        ),
                        const Divider(height: 1, indent: 55),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.1), shape: BoxShape.circle), child: const Icon(Icons.language_outlined, color: Colors.orange)),
                          title: Text(loc.isTurkish ? 'Uygulama Dili' : 'Application Language', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15)),
                          subtitle: Text('${loc.isTurkish ? 'Mevcut Dil' : 'Current Language'}: ${loc.translate('language')}', style: GoogleFonts.outfit(color: Colors.grey, fontSize: 12)),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10), border: Border.all(color: primaryColor.withValues(alpha: 0.2))),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('${loc.locale.toUpperCase()} ', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 12, color: primaryColor)),
                                Text(
                                  loc.locale == 'tr' ? '🇹🇷' : 
                                  loc.locale == 'en' ? '🇬🇧' :
                                  loc.locale == 'de' ? '🇩🇪' : '🇪🇸', 
                                  style: const TextStyle(fontSize: 14)
                                ),
                              ],
                            ),
                          ),
                          onTap: () => _showLanguageSelectionSheet(context, loc, primaryColor),
                        ),
                        const Divider(height: 1, indent: 55),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.blue.withValues(alpha: 0.1), shape: BoxShape.circle), child: const Icon(Icons.attach_money_outlined, color: Colors.blue)),
                          title: Text(loc.isTurkish ? 'Para Birimi' : 'Currency', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15)),
                          subtitle: Text(loc.isTurkish ? 'Uygulama para birimi tercihi' : 'Application currency preference', style: GoogleFonts.outfit(color: Colors.grey, fontSize: 12)),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10), border: Border.all(color: primaryColor.withValues(alpha: 0.2))),
                            child: Text(
                              currencyProvider.selectedCurrency, 
                              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 12, color: primaryColor)
                            ),
                          ),
                          onTap: () => _showCurrencySelectionSheet(context, currencyProvider, loc, primaryColor),
                        ),
                        const Divider(height: 1, indent: 55),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(color: Colors.teal.withValues(alpha: 0.1), shape: BoxShape.circle),
                            child: const Icon(Icons.fingerprint, color: Colors.teal),
                          ),
                          title: Text(loc.isTurkish ? 'Biyometrik Ödeme Onayı' : 'Biometric Payment Auth', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15)),
                          subtitle: Text(loc.isTurkish ? 'Cüzdan harcamalarında parmak izi/FaceID iste' : 'Require biometric verification for wallet purchases', style: GoogleFonts.outfit(color: Colors.grey, fontSize: 12)),
                          trailing: Switch.adaptive(
                            activeThumbColor: primaryColor,
                            value: auth.isBiometricsEnabled,
                            onChanged: (bool val) async {
                              if (val) {
                                final success = await BiometricService.authenticate(
                                  loc.isTurkish
                                      ? 'Biyometrik ödeme onayını etkinleştirmek için doğrulayın.'
                                      : 'Authenticate to enable biometric payment protection.',
                                );
                                if (success) {
                                  await auth.setBiometricsEnabled(true);
                                } else {
                                  final supported = await BiometricService.isBiometricsSupported();
                                  if (!supported) {
                                    if (context.mounted) {
                                      _showMockBiometricDialog(context, auth, loc);
                                    }
                                  } else {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(loc.isTurkish ? 'Doğrulama başarısız oldu.' : 'Biometric authentication failed.')),
                                      );
                                    }
                                  }
                                }
                              } else {
                                await auth.setBiometricsEnabled(false);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),
                  Card(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                    child: ListTile(
                      leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.redAccent.withValues(alpha: 0.1), shape: BoxShape.circle), child: const Icon(Icons.logout_outlined, color: Colors.redAccent)),
                      title: Text(loc.translate('logout'), style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.redAccent, fontSize: 15)),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.redAccent),
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            title: Text(loc.isTurkish ? 'Çıkış Yapılsın mı?' : 'Sign Out?', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
                            content: SingleChildScrollView(
                              child: Text(loc.isTurkish ? 'Hesabınızdan çıkış yapmak istediğinize emin misiniz?' : 'Are you sure you want to sign out from your account?', style: GoogleFonts.outfit()),
                            ),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(loc.translate('cancel'))),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  try {
                                    Provider.of<CartProvider>(context, listen: false).clearCart();
                                  } catch (_) {}
                                  try {
                                    Provider.of<SharedCartProvider>(context, listen: false).leaveSharedCart();
                                  } catch (_) {}
                                  try {
                                    Provider.of<SharedListProvider>(context, listen: false).leaveSharedList();
                                  } catch (_) {}
                                  auth.logout();
                                },
                                child: Text(loc.isTurkish ? 'Çıkış Yap' : 'Sign Out'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 8.0, bottom: 8.0, top: 4.0),
      child: Text(title, style: GoogleFonts.outfit(color: Colors.grey, fontWeight: FontWeight.w600, fontSize: 12, letterSpacing: 1.2)),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.1), shape: BoxShape.circle), child: Icon(icon, color: iconColor)),
      title: Text(title, style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15)),
      subtitle: Text(subtitle, style: GoogleFonts.outfit(color: Colors.grey, fontSize: 12)),
      trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
      onTap: onTap,
    );
  }
}
