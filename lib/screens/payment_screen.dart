import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/cart_provider.dart';
import '../providers/shared_cart_provider.dart';
import '../providers/localization_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/currency_provider.dart';
import 'payment/widgets/credit_card_widget.dart';
import 'payment/widgets/wallet_payment_view.dart';
import 'payment/widgets/payment_text_field.dart';
import 'payment/widgets/payment_method_selector.dart';
import 'payment/widgets/psp_selector_card.dart';
import 'payment/widgets/psp_checkout_sheet.dart';
import '../utils/card_input_formatters.dart';
import 'receipt_screen.dart';
import '../models/receipt.dart';
import '../core/config/app_environment.dart';
import '../services/biometric_service.dart';
import '../services/payment_gateway_config_service.dart';
import '../services/server_checkout_service.dart';
import '../services/storage_service.dart';
import 'payment/widgets/three_d_secure_dialog.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  String _cardNumber = '';
  String _cardHolder = '';
  String _expiryDate = '';
  String _cvv = '';
  bool _showBack = false;
  bool _isProcessing = false;
  bool _payWithWallet = false;
  bool _useLoyaltyPoints = false;
  final FocusNode _cvvFocusNode = FocusNode();
  Receipt? _groupReceipt;
  late PaymentPspType _selectedPsp;
  final PaymentGatewayConfigService _gatewayConfig = PaymentGatewayConfigService.instance;

  @override
  void initState() {
    super.initState();
    _selectedPsp = _gatewayConfig.resolveInitialProvider();
    _gatewayConfig.addListener(_onGatewayConfigChanged);
    _cvvFocusNode.addListener(() {
      setState(() => _showBack = _cvvFocusNode.hasFocus);
    });
  }

  void _onGatewayConfigChanged() {
    if (!mounted) return;
    setState(() {
      final enabled = _gatewayConfig.enabledCardProviders;
      if (enabled.isNotEmpty && !enabled.any((p) => p.type == _selectedPsp)) {
        _selectedPsp = enabled.first.type;
      }
    });
  }

  @override
  void dispose() {
    _gatewayConfig.removeListener(_onGatewayConfigChanged);
    _cvvFocusNode.dispose();
    super.dispose();
  }

  Future<void> _processExpressWalletPayment(
    String providerId,
    Map<String, dynamic> rawTokenResult,
    AuthProvider auth,
    CartProvider cart,
    LocalizationProvider localization,
    SharedCartProvider sharedCart,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() => _isProcessing = true);
    try {
      if (sharedCart.isSharedMode) {
        final amount = sharedCart.getPersonalShare(auth.uid);
        final receipt = await sharedCart.payPersonalShare(
          amount,
          providerId == 'apple_pay' ? 'Apple Pay' : 'Google Pay',
        );
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _groupReceipt = receipt;
          });
        }
        return;
      }

      double pointsDiscount = 0.0;
      int pointsUsed = 0;
      if (_useLoyaltyPoints && auth.loyaltyPoints > 0) {
        pointsDiscount = double.parse((min(cart.total, auth.loyaltyPoints * 0.01)).toStringAsFixed(2));
        pointsUsed = (pointsDiscount * 100).round();
      }

      try {
        final session = await ServerCheckoutService.createPaymentSession(
          provider: providerId,
          purpose: 'checkout',
          items: cart.items,
          activeStore: cart.activeStore,
          promoCode: cart.appliedPromoCode,
          loyaltyPointsToUse: pointsUsed,
          cartStartTime: cart.cartStartTime,
          isFreeGiftUnlocked: cart.isFreeGiftUnlocked,
          walletToken: rawTokenResult,
          underlyingProvider: providerId == 'apple_pay'
              ? _gatewayConfig.applePay.gateway
              : _gatewayConfig.googlePay.gateway,
          explicitUserId: auth.uid,
        );
        final verification = await ServerCheckoutService.verifyAndCompletePayment(
          sessionId: session.sessionId,
          explicitUserId: auth.uid,
        );
        if (verification.success && verification.receipt != null) {
          await StorageService.saveReceipt(verification.receipt!);
          cart.clearCart();
          if (mounted) {
            setState(() => _isProcessing = false);
            navigator.pushAndRemoveUntil(
              MaterialPageRoute(builder: (context) => ReceiptScreen(receipt: verification.receipt!)),
              (route) => route.isFirst,
            );
          }
          return;
        }
      } catch (serverErr) {
        if (AppEnvironment.isProduction) rethrow;
        if (kDebugMode) {
          debugPrint('[PaymentScreen] Express wallet Dev fallback ($serverErr)');
        }
      }

      final receipt = await cart.checkout(
        providerId == 'apple_pay' ? 'Apple Pay' : 'Google Pay',
        loyaltyDiscount: pointsDiscount,
        loyaltyPointsUsed: pointsUsed,
      );
      if (mounted) {
        setState(() => _isProcessing = false);
        navigator.pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => ReceiptScreen(receipt: receipt)),
          (route) => route.isFirst,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text(e.toString().replaceAll('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _processPayment(
    AuthProvider auth, 
    CartProvider cart, 
    LocalizationProvider localization,
    SharedCartProvider sharedCart
  ) async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    if (_gatewayConfig.enabledCardProviders.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text(
            localization.isTurkish
                ? 'Aktif kart ödeme sağlayıcısı bulunamadı.'
                : 'No active card payment provider.',
          ),
        ),
      );
      return;
    }

    final totalCharge = sharedCart.isSharedMode ? sharedCart.getPersonalShare(auth.uid) : cart.total;
    final cardClean = _cardNumber.replaceAll(' ', '');
    final last4 = cardClean.length >= 4 ? cardClean.substring(cardClean.length - 4) : '4242';

    if (sharedCart.isSharedMode) {
      final messenger = ScaffoldMessenger.of(context);
      setState(() => _isProcessing = true);

      try {
        PaymentSessionInitResult? session;
        try {
          session = await ServerCheckoutService.createPaymentSession(
            provider: _selectedPsp.id,
            purpose: 'shared_cart_share',
            sharedCartId: sharedCart.sharedCartId,
            items: sharedCart.items,
            topUpAmount: totalCharge,
            explicitUserId: auth.uid,
          );
        } catch (initErr) {
          if (AppEnvironment.isProduction) rethrow;
          if (kDebugMode) {
            debugPrint('[PaymentScreen] SharedCart Dev/Staging PSP session fallback ($initErr)');
          }
        }

        if (!mounted) return;
        setState(() => _isProcessing = false);

        if (session != null && session.checkoutUrl != null && session.checkoutUrl!.isNotEmpty) {
          final confirmed = await PspCheckoutSheet.show(
            context,
            provider: _selectedPsp,
            session: session,
            isTurkish: localization.isTurkish,
          );
          if (confirmed != true) return;
        } else {
          final threeDsSuccess = await ThreeDSecureDialog.show(
            context,
            amount: session?.amount ?? totalCharge,
            cardLast4: last4,
            cardHolder: _cardHolder,
            isTurkish: localization.isTurkish,
            providerName: _selectedPsp.displayName,
          );
          if (threeDsSuccess != true) {
            if (mounted) {
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor: Colors.redAccent,
                  content: Text(
                    localization.isTurkish
                        ? '3D Secure banka doğrulaması onaylanmadı veya iptal edildi.'
                        : '3D Secure authentication failed or cancelled.',
                  ),
                ),
              );
            }
            return;
          }
        }

        if (!mounted) return;
        setState(() => _isProcessing = true);

        if (session != null) {
          final verification = await ServerCheckoutService.verifyAndCompletePayment(
            sessionId: session.sessionId,
            explicitUserId: auth.uid,
          );
          if (!verification.success) {
            throw Exception(
              localization.isTurkish
                  ? 'Ödeme sağlayıcısı doğrulaması tamamlanamadı.'
                  : 'Payment provider verification failed.',
            );
          }
        }

        final receipt = await sharedCart.payPersonalShare(
          totalCharge,
          _selectedPsp.displayName,
          paymentSessionId: session?.sessionId,
        );
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _groupReceipt = receipt;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isProcessing = false);
          messenger.showSnackBar(
            SnackBar(
              backgroundColor: Colors.redAccent,
              content: Text(e.toString().replaceAll('Exception: ', '')),
            ),
          );
        }
      }
      return;
    }

    double pointsDiscount = 0.0;
    int pointsUsed = 0;
    if (_useLoyaltyPoints && auth.loyaltyPoints > 0) {
      pointsDiscount = double.parse((min(cart.total, auth.loyaltyPoints * 0.01)).toStringAsFixed(2));
      pointsUsed = (pointsDiscount * 100).round();
    }

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isProcessing = true);

    try {
      PaymentSessionInitResult? session;
      try {
        session = await ServerCheckoutService.createPaymentSession(
          provider: _selectedPsp.id,
          purpose: 'checkout',
          items: cart.items,
          activeStore: cart.activeStore,
          promoCode: cart.appliedPromoCode,
          loyaltyPointsToUse: pointsUsed,
          cartStartTime: cart.cartStartTime,
          isFreeGiftUnlocked: cart.isFreeGiftUnlocked,
          explicitUserId: auth.uid,
        );
      } catch (initErr) {
        if (AppEnvironment.isProduction) rethrow;
        if (kDebugMode) {
          debugPrint('[PaymentScreen] Dev/Staging PSP session fallback ($initErr)');
        }
      }

      if (!mounted) return;
      setState(() => _isProcessing = false);

      if (session != null && session.checkoutUrl != null && session.checkoutUrl!.isNotEmpty) {
        final confirmed = await PspCheckoutSheet.show(
          context,
          provider: _selectedPsp,
          session: session,
          isTurkish: localization.isTurkish,
        );
        if (confirmed != true) return;
      } else {
        final threeDsSuccess = await ThreeDSecureDialog.show(
          context,
          amount: session?.amount ?? totalCharge,
          cardLast4: last4,
          cardHolder: _cardHolder,
          isTurkish: localization.isTurkish,
          providerName: _selectedPsp.displayName,
        );
        if (threeDsSuccess != true) {
          if (mounted) {
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: Colors.redAccent,
                content: Text(
                  localization.isTurkish
                      ? '3D Secure banka doğrulaması onaylanmadı veya iptal edildi.'
                      : '3D Secure authentication failed or cancelled.',
                ),
              ),
            );
          }
          return;
        }
      }

      if (!mounted) return;
      setState(() => _isProcessing = true);

      if (session != null) {
        final verification = await ServerCheckoutService.verifyAndCompletePayment(
          sessionId: session.sessionId,
          explicitUserId: auth.uid,
        );
        if (verification.success && verification.receipt != null) {
          await StorageService.saveReceipt(verification.receipt!);
          cart.clearCart();
          if (mounted) {
            setState(() => _isProcessing = false);
            navigator.pushAndRemoveUntil(
              MaterialPageRoute(builder: (context) => ReceiptScreen(receipt: verification.receipt!)),
              (route) => route.isFirst,
            );
          }
          return;
        }
      }

      final receipt = await cart.checkout(
        _selectedPsp.displayName,
        loyaltyDiscount: pointsDiscount,
        loyaltyPointsUsed: pointsUsed,
      );

      if (mounted) {
        setState(() => _isProcessing = false);
        navigator.pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => ReceiptScreen(receipt: receipt)),
          (route) => route.isFirst,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text(e.toString().replaceAll('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _processWalletPayment(
    AuthProvider auth, 
    CartProvider cart, 
    LocalizationProvider loc,
    SharedCartProvider sharedCart
  ) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    if (auth.isBiometricsEnabled) {
      setState(() => _isProcessing = true);
      final authenticated = await BiometricService.authenticate(
        loc.isTurkish
            ? 'Ödemenizi onaylamak için lütfen biyometrik doğrulama yapın.'
            : 'Please authenticate to confirm your wallet payment.'
      );
      if (!mounted) return;
      if (!authenticated) {
        setState(() => _isProcessing = false);
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text(loc.isTurkish ? 'Biyometrik doğrulama başarısız oldu veya iptal edildi.' : 'Biometric verification failed or cancelled.'),
          ),
        );
        return;
      }
    }

    setState(() => _isProcessing = true);
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;

    if (sharedCart.isSharedMode) {
      final amount = sharedCart.getPersonalShare(auth.uid);
      if (amount > 0.0 && auth.balance < amount) {
        setState(() => _isProcessing = false);
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text(loc.isTurkish ? 'Yetersiz cüzdan bakiyesi.' : 'Insufficient wallet balance.'),
          ),
        );
        return;
      }
      try {
        final receipt = await sharedCart.payPersonalShare(amount, loc.isTurkish ? 'Cüzdan' : 'Wallet');
        if (auth.isMockAuthenticated && amount > 0.0) {
          await auth.spendBalance(amount);
        }
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _groupReceipt = receipt;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isProcessing = false);
          final cleanMsg = e.toString().replaceAll('Exception: ', '').trim();
          messenger.showSnackBar(
            SnackBar(
              backgroundColor: Colors.redAccent,
              content: Text(cleanMsg.isNotEmpty
                  ? cleanMsg
                  : (loc.isTurkish ? 'Grup cüzdan ödemesi başarısız oldu.' : 'Group wallet payment failed.')),
            ),
          );
        }
      }
      return;
    }

    double pointsDiscount = 0.0;
    int pointsUsed = 0;
    if (_useLoyaltyPoints && auth.loyaltyPoints > 0) {
      pointsDiscount = double.parse((min(cart.total, auth.loyaltyPoints * 0.01)).toStringAsFixed(2));
      pointsUsed = (pointsDiscount * 100).round();
    }

    double finalPayable = max(0.0, cart.total - pointsDiscount);

    // Ön kontrol: İstemci bakiyesi yetersizse baştan kullanıcıyı uyar
    if (finalPayable > 0.0 && auth.balance < finalPayable) {
      setState(() => _isProcessing = false);
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text(loc.isTurkish
              ? 'Yetersiz cüzdan bakiyesi! Lütfen bakiye yükleyin veya farklı bir ödeme yöntemi seçin.'
              : 'Insufficient wallet balance! Please top up or choose another payment method.'),
        ),
      );
      return;
    }

    try {
      final receipt = await cart.checkout(
        loc.isTurkish ? 'Cüzdan' : 'Wallet',
        loyaltyDiscount: pointsDiscount,
        loyaltyPointsUsed: pointsUsed,
      );

      // Mock oturum modunda yerel bakiye senkronizasyonu
      if (auth.isMockAuthenticated && finalPayable > 0.0) {
        await auth.spendBalance(finalPayable);
      }

      if (mounted) {
        setState(() => _isProcessing = false);
        navigator.pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => ReceiptScreen(receipt: receipt)),
          (route) => route.isFirst,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        final cleanMsg = e.toString().replaceAll('Exception: ', '').replaceAll('failed-precondition: ', '').trim();
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text(cleanMsg.isNotEmpty
                ? cleanMsg
                : (loc.isTurkish ? 'Ödeme işlemi başarısız oldu.' : 'Payment failed.')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final localization = Provider.of<LocalizationProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final cart = Provider.of<CartProvider>(context);
    final sharedCart = Provider.of<SharedCartProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final currency = Provider.of<CurrencyProvider>(context);
    final isDark = themeProvider.isDarkMode;

    // Direct redirection for group payment complete
    if (sharedCart.isSharedMode && sharedCart.status == 'completed' && _groupReceipt != null) {
      final pendingReceipt = _groupReceipt!;
      _groupReceipt = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => ReceiptScreen(receipt: pendingReceipt)),
          (route) => route.isFirst,
        );
      });
    }

    // Waiting Screen view for already paid members in Group cart
    if (sharedCart.isSharedMode && sharedCart.getPersonalPaymentStatus(authProvider.uid) == 'paid') {
      return Scaffold(
        appBar: AppBar(
          title: Text(localization.isTurkish ? 'Grup Ödemesi Bekleniyor' : 'Waiting for Group Payment'),
          automaticallyImplyLeading: false,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: const CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Colors.teal)),
                ),
                const SizedBox(height: 24),
                Text(
                  localization.isTurkish ? 'Ödemeniz Alındı!' : 'Payment Received!',
                  style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  localization.isTurkish
                      ? 'Diğer grup üyelerinin ödemelerini tamamlaması bekleniyor. Lütfen bekleyin...'
                      : 'Waiting for other group members to complete payments...',
                  style: GoogleFonts.outfit(color: Colors.grey, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                Card(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          localization.isTurkish ? 'Grup Ödeme Durumu' : 'Group Payment Status',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        const Divider(height: 24),
                        ...sharedCart.members.map((member) {
                          final memberUid = member['uid'];
                          final name = member['name'];
                          final paid = sharedCart.getPersonalPaymentStatus(memberUid) == 'paid';
                          final share = sharedCart.getPersonalShare(memberUid);
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    name?.toString() ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(fontSize: 14),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      currency.format(share),
                                      style: GoogleFonts.outfit(fontSize: 13, color: Colors.grey),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      paid ? Icons.check_circle : Icons.hourglass_empty,
                                      color: paid ? Colors.green : Colors.orange,
                                      size: 18,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                if (sharedCart.status == 'completed' && _groupReceipt != null) ...[
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade600),
                      onPressed: () {
                        final rec = _groupReceipt!;
                        _groupReceipt = null;
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (context) => ReceiptScreen(receipt: rec)),
                          (route) => route.isFirst,
                        );
                      },
                      child: Text(
                        localization.isTurkish ? 'Fişi Görüntüle' : 'View Receipt',
                        style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ]
              ],
            ),
          ),
        ),
      );
    }

    final double payableAmount = sharedCart.isSharedMode
        ? sharedCart.getPersonalShare(authProvider.uid)
        : max(0.0, cart.total - (_useLoyaltyPoints ? authProvider.loyaltyPoints * 0.01 : 0.0));

    final double pointsDiscount = _useLoyaltyPoints ? double.parse((min(cart.total, authProvider.loyaltyPoints * 0.01)).toStringAsFixed(2)) : 0.0;

    if (_isProcessing) {
      return Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
        body: _buildProcessingLoader(localization),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
      appBar: AppBar(
        title: Text(localization.translate('payment'), style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PaymentMethodSelector(
              payWithWallet: _payWithWallet,
              isDarkMode: isDark,
              localization: localization,
              onMethodSelected: (val) => setState(() => _payWithWallet = val),
            ),
            const SizedBox(height: 24),
            if (_payWithWallet)
              WalletPaymentView(
                auth: authProvider,
                cart: cart,
                loc: localization,
                themeProvider: themeProvider,
                customPayableAmount: payableAmount,
              )
            else ...[
              ExpressWalletPaySection(
                amount: payableAmount,
                gatewayConfig: _gatewayConfig,
                localization: localization,
                isDarkMode: isDark,
                onNativePayAuthorized: (providerId, rawToken) => _processExpressWalletPayment(
                  providerId,
                  rawToken,
                  authProvider,
                  cart,
                  localization,
                  sharedCart,
                ),
                onPayError: (errMsg) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(backgroundColor: Colors.redAccent, content: Text(errMsg)),
                  );
                },
              ),
              PspSelectorCard(
                providers: _gatewayConfig.enabledCardProviders,
                selectedProvider: _selectedPsp,
                isDarkMode: isDark,
                localization: localization,
                onSelected: (psp) => setState(() => _selectedPsp = psp),
              ),
              const SizedBox(height: 18),
              CreditCardWidget(
                cardNumber: _cardNumber,
                cardHolder: _cardHolder,
                expiryDate: _expiryDate,
                cvv: _cvv,
                showBack: _showBack,
                isDarkMode: isDark,
              ),
              const SizedBox(height: 32),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    PaymentTextField(
                      labelText: localization.translate('card_number'),
                      hintText: 'XXXX XXXX XXXX XXXX',
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(16),
                        CardNumberInputFormatter(),
                      ],
                      validator: (value) {
                        if (value == null || value.trim().length < 19) {
                          return localization.isTurkish ? 'Hatalı Kart Numarası' : 'Invalid Card Number';
                        }
                        return null;
                      },
                      onChanged: (value) => setState(() => _cardNumber = value),
                    ),
                    const SizedBox(height: 16),
                    PaymentTextField(
                      labelText: localization.translate('card_holder'),
                      hintText: 'AD SOYAD',
                      keyboardType: TextInputType.name,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return localization.isTurkish ? 'İsim girmek zorunludur' : 'Name is required';
                        }
                        return null;
                      },
                      onChanged: (value) => setState(() => _cardHolder = value.toUpperCase()),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: PaymentTextField(
                            labelText: localization.translate('expiry'),
                            hintText: 'AA/YY',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                              CardMonthInputFormatter(),
                            ],
                            validator: (value) {
                              if (value == null || value.trim().length < 5) {
                                return localization.isTurkish ? 'Hatalı' : 'Invalid';
                              }
                              return null;
                            },
                            onChanged: (value) => setState(() => _expiryDate = value),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: PaymentTextField(
                            labelText: localization.translate('cvv'),
                            hintText: 'XXX',
                            focusNode: _cvvFocusNode,
                            obscureText: true,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(3),
                            ],
                            validator: (value) {
                              if (value == null || value.trim().length < 3) {
                                return localization.isTurkish ? 'Hata' : 'Err';
                              }
                              return null;
                            },
                            onChanged: (value) => setState(() => _cvv = value),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            if (!sharedCart.isSharedMode && authProvider.loyaltyPoints > 0) ...[
              Card(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
                child: SwitchListTile.adaptive(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  secondary: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.stars, color: Colors.amber),
                  ),
                  title: Text(
                    localization.isTurkish ? 'Sadakat Puanlarımı Kullan' : 'Use Loyalty Points',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: Text(
                    localization.isTurkish
                        ? 'Mevcut: ${authProvider.loyaltyPoints} Puan (${currency.format(authProvider.loyaltyPoints * 0.01)} indirim)'
                        : 'Available: ${authProvider.loyaltyPoints} Puan (${currency.format(authProvider.loyaltyPoints * 0.01)} discount)',
                    style: GoogleFonts.outfit(color: Colors.grey, fontSize: 12),
                  ),
                  activeThumbColor: Colors.teal.shade500,
                  value: _useLoyaltyPoints,
                  onChanged: (val) => setState(() => _useLoyaltyPoints = val),
                ),
              ),
              const SizedBox(height: 20),
            ] else ...[
              const SizedBox(height: 40),
            ],
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        sharedCart.isSharedMode
                            ? (localization.isTurkish ? 'Grup Sepet Tutarı:' : 'Group Cart Total:')
                            : (localization.isTurkish ? 'Sepet Tutarı:' : 'Cart Total:'),
                        style: GoogleFonts.outfit(fontWeight: FontWeight.w500, fontSize: 14),
                      ),
                      Text(
                        currency.format(sharedCart.isSharedMode ? sharedCart.total : cart.total),
                        style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                    ],
                  ),
                  if (!sharedCart.isSharedMode && _useLoyaltyPoints && authProvider.loyaltyPoints > 0) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          localization.isTurkish ? 'Puan İndirimi:' : 'Points Discount:',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.w500, fontSize: 14, color: Colors.amber.shade700),
                        ),
                        Text(
                          '-${currency.format(pointsDiscount)}',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.amber.shade700),
                        ),
                      ],
                    ),
                  ],
                  if (sharedCart.isSharedMode) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          localization.isTurkish ? 'Ödeme Payınız:' : 'Your Share:',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.teal.shade700),
                        ),
                        Text(
                          currency.format(payableAmount),
                          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.teal.shade700),
                        ),
                      ],
                    ),
                  ],
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        localization.isTurkish ? 'Ödenecek Tutar:' : 'Total Payable:',
                        style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Text(
                        currency.format(payableAmount),
                        style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 20, color: Colors.teal.shade600),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade600,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 3,
                ),
                onPressed: (_payWithWallet && authProvider.balance < payableAmount)
                    ? null
                    : () {
                        if (_payWithWallet) {
                          _processWalletPayment(authProvider, cart, localization, sharedCart);
                        } else {
                          _processPayment(authProvider, cart, localization, sharedCart);
                        }
                      },
                child: Text(
                  '${currency.format(payableAmount)} ${localization.translate('pay_now')}',
                  style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProcessingLoader(LocalizationProvider localization) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(Colors.teal), strokeWidth: 5),
          const SizedBox(height: 24),
          Text(
            localization.isTurkish ? 'Ödemeniz Güvenli Şekilde Alınıyor...' : 'Processing Secure Payment...',
            style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            localization.isTurkish ? 'Lütfen tarayıcınızı kapatmayın.' : 'Please do not close this screen.',
            style: GoogleFonts.outfit(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
