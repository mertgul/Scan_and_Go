import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pay/pay.dart';
import '../../../core/config/app_environment.dart';
import '../../../providers/localization_provider.dart';
import '../../../services/biometric_service.dart';
import '../../../services/payment_gateway_config_service.dart';

class PspSelectorCard extends StatelessWidget {
  final List<PspGatewaySetting> providers;
  final PaymentPspType selectedProvider;
  final bool isDarkMode;
  final LocalizationProvider localization;
  final ValueChanged<PaymentPspType> onSelected;

  const PspSelectorCard({
    super.key,
    required this.providers,
    required this.selectedProvider,
    required this.isDarkMode,
    required this.localization,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (providers.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
        ),
        child: Text(
          localization.isTurkish
              ? 'Şu anda aktif bir kart ödeme sağlayıcısı bulunmuyor.'
              : 'No active card payment provider is currently available.',
          style: GoogleFonts.outfit(color: Colors.redAccent, fontWeight: FontWeight.w600, fontSize: 13),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 17, color: Colors.teal.shade600),
              const SizedBox(width: 6),
              Text(
                localization.isTurkish ? 'Ödeme Altyapısı Seçin' : 'Select Payment Provider',
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: providers.map((setting) {
              final isSelected = setting.type == selectedProvider;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onSelected(setting.type),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.teal.shade600
                            : (isDarkMode ? Colors.grey.shade900 : Colors.white),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? Colors.teal.shade600
                              : (isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300),
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            setting.type.displayName,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: isSelected
                                  ? Colors.white
                                  : (isDarkMode ? Colors.white : Colors.black87),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            setting.isLive ? '3DS • Canlı' : 'Sandbox',
                            style: GoogleFonts.outfit(
                              fontSize: 10,
                              color: isSelected ? Colors.white70 : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class ExpressWalletPaySection extends StatelessWidget {
  final double amount;
  final PaymentGatewayConfigService gatewayConfig;
  final LocalizationProvider localization;
  final bool isDarkMode;
  final void Function(String providerId, Map<String, dynamic> rawTokenResult) onNativePayAuthorized;
  final void Function(String errorMessage) onPayError;

  const ExpressWalletPaySection({
    super.key,
    required this.amount,
    required this.gatewayConfig,
    required this.localization,
    required this.isDarkMode,
    required this.onNativePayAuthorized,
    required this.onPayError,
  });

  List<PaymentItem> get _paymentItems => [
        PaymentItem(
          label: 'Scan & Go',
          amount: amount.toStringAsFixed(2),
          status: PaymentItemStatus.final_price,
        ),
      ];

  Future<void> _handleExpressPress({
    required String providerId,
    required VoidCallback proceedNativeOrSandbox,
  }) async {
    final authenticated = await BiometricService.authenticate(
      localization.isTurkish
          ? '${providerId == 'apple_pay' ? 'Apple Pay' : 'Google Pay'} ödemesini onaylayın.'
          : 'Authenticate to authorize express payment.',
    );
    if (!authenticated && AppEnvironment.isProduction) {
      onPayError(
        localization.isTurkish
            ? 'Biyometrik doğrulama başarısız oldu veya iptal edildi.'
            : 'Biometric authentication failed or cancelled.',
      );
      return;
    }
    proceedNativeOrSandbox();
  }

  @override
  Widget build(BuildContext context) {
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final showApplePay = gatewayConfig.applePay.enabled && (isIos || !AppEnvironment.isProduction);
    final showGooglePay = gatewayConfig.googlePay.enabled && (isAndroid || !AppEnvironment.isProduction);

    if (!showApplePay && !showGooglePay) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1E293B) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.fingerprint, size: 18, color: Colors.teal),
              const SizedBox(width: 6),
              Text(
                localization.isTurkish ? 'Hızlı Biyometrik Ödeme' : 'Express Biometric Pay',
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (showApplePay)
            isIos
                ? ApplePayButton(
                    paymentConfiguration: PaymentConfiguration.fromJsonString(
                      gatewayConfig.applePay.toPayConfigJson(),
                    ),
                    paymentItems: _paymentItems,
                    style: isDarkMode ? ApplePayButtonStyle.white : ApplePayButtonStyle.black,
                    type: ApplePayButtonType.buy,
                    width: double.infinity,
                    height: 46,
                    onPaymentResult: (result) async {
                      await _handleExpressPress(
                        providerId: 'apple_pay',
                        proceedNativeOrSandbox: () => onNativePayAuthorized('apple_pay', result),
                      );
                    },
                    onError: (err) => onPayError('Apple Pay hatası: $err'),
                  )
                : SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.apple, size: 20),
                      label: Text('Apple Pay (${localization.isTurkish ? 'Biyometrik Onay' : 'Biometric'})'),
                      onPressed: () => _handleExpressPress(
                        providerId: 'apple_pay',
                        proceedNativeOrSandbox: () => onNativePayAuthorized('apple_pay', {
                          'sandboxExpress': true,
                          'provider': 'apple_pay',
                        }),
                      ),
                    ),
                  ),
          if (showApplePay && showGooglePay) const SizedBox(height: 8),
          if (showGooglePay)
            isAndroid
                ? GooglePayButton(
                    paymentConfiguration: PaymentConfiguration.fromJsonString(
                      gatewayConfig.googlePay.toPayConfigJson(),
                    ),
                    paymentItems: _paymentItems,
                    theme: isDarkMode ? GooglePayButtonTheme.light : GooglePayButtonTheme.dark,
                    type: GooglePayButtonType.pay,
                    width: double.infinity,
                    height: 46,
                    onPaymentResult: (result) async {
                      await _handleExpressPress(
                        providerId: 'google_pay',
                        proceedNativeOrSandbox: () => onNativePayAuthorized('google_pay', result),
                      );
                    },
                    onError: (err) => onPayError('Google Pay hatası: $err'),
                  )
                : SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.g_mobiledata, size: 22),
                      label: Text('Google Pay (${localization.isTurkish ? 'Biyometrik Onay' : 'Biometric'})'),
                      onPressed: () => _handleExpressPress(
                        providerId: 'google_pay',
                        proceedNativeOrSandbox: () => onNativePayAuthorized('google_pay', {
                          'sandboxExpress': true,
                          'provider': 'google_pay',
                        }),
                      ),
                    ),
                  ),
        ],
      ),
    );
  }
}
