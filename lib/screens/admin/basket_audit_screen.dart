import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../widgets/app_cached_image.dart';
import '../../models/receipt.dart';
import '../../models/cart_item.dart';
import '../../providers/localization_provider.dart';
import '../../providers/theme_provider.dart';
import 'widgets/basket_audit_warnings.dart';
import 'widgets/basket_audit_scanner.dart';
import '../../core/config/app_environment.dart';
import '../../services/smart_scale_service.dart';
import '../../services/gate_security_token_service.dart';
import '../../services/server_checkout_service.dart';

class BasketAuditScreen extends StatefulWidget {
  final Receipt receipt;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;

  const BasketAuditScreen({
    super.key,
    required this.receipt,
    required this.localization,
    required this.themeProvider,
  });

  @override
  State<BasketAuditScreen> createState() => _BasketAuditScreenState();
}

class _BasketAuditScreenState extends State<BasketAuditScreen> {
  final List<CartItem> _auditItems = [];
  final Map<String, bool> _verifiedMap = {};
  bool _isSubmitting = false;

  late BasketWeightAnalysis _weightAnalysis;
  double? _measuredScaleWeightGrams;
  WeightVerificationResult? _weightVerificationResult;
  bool _isReadingScale = false;

  @override
  void initState() {
    super.initState();
    _selectAuditItems();
    _initWeightAnalysis();
  }

  void _initWeightAnalysis() {
    _weightAnalysis = SmartScaleService.analyzeReceiptWeight(widget.receipt);
    _measuredScaleWeightGrams = SmartScaleService.simulateBleScaleReading(
      _weightAnalysis.totalExpectedWeightGrams,
    );
    _weightVerificationResult = SmartScaleService.verifyWeight(
      expectedWeightGrams: _weightAnalysis.totalExpectedWeightGrams,
      physicalWeightGrams: _measuredScaleWeightGrams!,
    );
  }

  Future<void> _readFromScale() async {
    setState(() => _isReadingScale = true);
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() {
      _measuredScaleWeightGrams = SmartScaleService.simulateBleScaleReading(
        _weightAnalysis.totalExpectedWeightGrams,
      );
      _weightVerificationResult = SmartScaleService.verifyWeight(
        expectedWeightGrams: _weightAnalysis.totalExpectedWeightGrams,
        physicalWeightGrams: _measuredScaleWeightGrams!,
      );
      _isReadingScale = false;
    });
  }

  void _selectAuditItems() {
    final items = List<CartItem>.from(widget.receipt.items);
    if (items.length <= 3) {
      _auditItems.addAll(items);
    } else {
      final random = Random();
      final indices = <int>{};
      while (indices.length < 3) {
        indices.add(random.nextInt(items.length));
      }
      for (var idx in indices) {
        _auditItems.add(items[idx]);
      }
    }
    for (var item in _auditItems) {
      _verifiedMap[item.product.id] = false;
    }
  }

  void _verifyItemManually(String productId) {
    setState(() {
      _verifiedMap[productId] = !(_verifiedMap[productId] ?? false);
    });
  }

  Future<void> _scanBarcodeToVerify(CartItem targetItem) async {
    final localization = widget.localization;
    final scannedBarcode = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.black,
      builder: (ctx) => BasketAuditScanner(localization: localization),
    );

    if (scannedBarcode == null) return;

    if (scannedBarcode.trim() == targetItem.product.barcode.trim()) {
      setState(() {
        _verifiedMap[targetItem.product.id] = true;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(localization.isTurkish ? 'Ürün başarıyla doğrulandı!' : 'Product successfully verified!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } else {
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(localization.isTurkish ? 'Hatalı Barkod' : 'Invalid Barcode', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Text(
                localization.isTurkish
                    ? 'Okutulan barkod sepet elemanı ile eşleşmedi!\n\nOkutulan: $scannedBarcode\nBeklenen: ${targetItem.product.barcode}'
                    : 'Scanned barcode did not match the expected cart item!\n\nScanned: $scannedBarcode\nExpected: ${targetItem.product.barcode}',
                style: GoogleFonts.outfit(),
              ),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tamam'))],
          ),
        );
      }
    }
  }

  Future<void> _submitAudit(String finalStatus) async {
    setState(() => _isSubmitting = true);
    try {
      final receiptRef = FirebaseFirestore.instance.collection('receipts').doc(widget.receipt.id);
      await receiptRef.update({'auditStatus': finalStatus});

      if (finalStatus == 'approved') {
        // Öncelikli olarak sunucu taraflı güvenli SG_GATE_v2 QR yenilemesi yap
        final serverQr = await ServerCheckoutService.renewGateToken(receiptId: widget.receipt.id);
        if (serverQr.isEmpty && !AppEnvironment.isProduction) {
          final verifiedQr = GateSecurityTokenService.generateGateToken(
            statusPrefix: 'VERIFIED_EXIT',
            receiptId: widget.receipt.id,
            validDuration: const Duration(minutes: 5),
          );
          await receiptRef.update({'qrData': verifiedQr});
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.localization.isTurkish
                  ? (finalStatus == 'approved' ? 'Sepet denetimi onaylandı. Turnike açıldı!' : 'Uyuşmazlık bildirildi.')
                  : (finalStatus == 'approved' ? 'Basket audit approved. Gate opened!' : 'Discrepancy reported.'),
            ),
            backgroundColor: finalStatus == 'approved' ? Colors.green : Colors.redAccent,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.themeProvider.isDarkMode;
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final localization = widget.localization;
    final allVerified = _verifiedMap.values.every((v) => v == true);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          localization.isTurkish ? 'Sepet Güvenlik Denetimi' : 'Basket Security Audit',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
      ),
      body: _isSubmitting
          ? const Center(child: CircularProgressIndicator(color: Colors.teal))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BasketAuditWarnings(receipt: widget.receipt, localization: localization),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(localization.isTurkish ? 'Fiş Detayları' : 'Receipt Details', style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey)),
                        const SizedBox(height: 8),
                        Text(widget.receipt.id, style: GoogleFonts.shareTechMono(fontSize: 15, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text(
                          '${widget.receipt.date.day}.${widget.receipt.date.month}.${widget.receipt.date.year} - ${widget.receipt.date.hour}:${widget.receipt.date.minute.toString().padLeft(2, '0')} • ${widget.receipt.items.length} ${localization.translate('item')}',
                          style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    localization.isTurkish 
                        ? 'Lütfen sepetten rastgele seçilen aşağıdaki 3 ürünü fiziksel olarak doğrulayın:'
                        : 'Please physically verify the following 3 randomly selected items from the basket:',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  ..._auditItems.map((item) {
                    final isVerified = _verifiedMap[item.product.id] ?? false;
                    final name = localization.isTurkish ? item.product.turkishName : item.product.name;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: isVerified ? Colors.green.shade500 : (isDark ? Colors.grey.shade800 : Colors.grey.shade200), width: isVerified ? 2 : 1),
                      ),
                      child: Row(
                        children: [
                          AppCachedImage(
                            imageUrl: item.product.imageUrl,
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name, style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 4),
                                Text('${localization.translate('barcode')}: ${item.product.barcode}', style: GoogleFonts.shareTechMono(fontSize: 11, color: Colors.grey)),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(color: Colors.teal.shade500.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                                  child: Text(
                                    localization.isTurkish ? 'Sepetteki Adet: ${item.quantity}' : 'Qty in Basket: ${item.quantity}',
                                    style: GoogleFonts.outfit(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.teal.shade600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            children: [
                              IconButton(
                                icon: Icon(Icons.qr_code_scanner, color: isVerified ? Colors.green : Colors.grey.shade600),
                                onPressed: () => _scanBarcodeToVerify(item),
                              ),
                              Checkbox(activeColor: Colors.green, value: isVerified, onChanged: (_) => _verifyItemManually(item.product.id)),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                  // IoT Akıllı Terazi Tartı İstasyonu Kontrolü (Section 2.5)
                  Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 24),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _weightVerificationResult?.isPassed == true
                            ? Colors.green.shade500
                            : Colors.orange.shade500,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (_weightVerificationResult?.isPassed == true
                                  ? Colors.green
                                  : Colors.orange)
                              .withValues(alpha: 0.08),
                          blurRadius: 16,
                          spreadRadius: 2,
                        )
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.teal.shade500.withValues(alpha: 0.15),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.scale, color: Colors.tealAccent, size: 22),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  localization.isTurkish
                                      ? 'Akıllı Terazi & Tartı İstasyonu'
                                      : 'Smart Scale Station',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                            IconButton(
                              tooltip: localization.isTurkish
                                  ? 'Tartı İstasyonundan Yeniden Oku (BLE)'
                                  : 'Re-read from Scale (BLE)',
                              icon: _isReadingScale
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.teal),
                                    )
                                  : const Icon(Icons.refresh, color: Colors.teal),
                              onPressed: _isReadingScale ? null : _readFromScale,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      localization.isTurkish ? 'Beklenen Sepet' : 'Expected Basket',
                                      style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_weightAnalysis.totalExpectedWeightGrams.toStringAsFixed(0)} g',
                                      style: GoogleFonts.shareTechMono(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '(${_weightAnalysis.totalExpectedWeightKg.toStringAsFixed(2)} kg)',
                                      style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      localization.isTurkish ? 'Fiziksel Tartım (BLE)' : 'Physical Scale (BLE)',
                                      style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_measuredScaleWeightGrams?.toStringAsFixed(0) ?? "0"} g',
                                      style: GoogleFonts.shareTechMono(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: _weightVerificationResult?.isPassed == true
                                            ? Colors.green
                                            : Colors.orangeAccent,
                                      ),
                                    ),
                                    Text(
                                      '(${((_measuredScaleWeightGrams ?? 0) / 1000.0).toStringAsFixed(2)} kg)',
                                      style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: (_weightVerificationResult?.isPassed == true
                                    ? Colors.green
                                    : Colors.orange)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _weightVerificationResult?.isPassed == true
                                    ? Icons.check_circle_outline
                                    : Icons.warning_amber_rounded,
                                size: 16,
                                color: _weightVerificationResult?.isPassed == true
                                    ? Colors.green
                                    : Colors.orange.shade700,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _weightVerificationResult?.message ?? '',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _weightVerificationResult?.isPassed == true
                                        ? Colors.green.shade600
                                        : Colors.orange.shade800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.redAccent, width: 1.5), foregroundColor: Colors.redAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), padding: const EdgeInsets.symmetric(vertical: 14)),
                          icon: const Icon(Icons.close),
                          label: Text(localization.isTurkish ? 'Uyuşmazlık Bildir' : 'Report Discrepancy', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
                          onPressed: () => _submitAudit('rejected'),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), padding: const EdgeInsets.symmetric(vertical: 14)),
                          icon: const Icon(Icons.check),
                          label: Text(localization.isTurkish ? 'Doğrulamayı Tamamla' : 'Complete Verification', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
                          onPressed: allVerified ? () => _submitAudit('approved') : null,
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
