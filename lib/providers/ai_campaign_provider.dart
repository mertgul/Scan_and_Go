import 'dart:async';
import 'package:flutter/material.dart';
import '../providers/cart_provider.dart';
import '../services/database_service.dart';
import '../models/coupon.dart';

class AICampaignProvider with ChangeNotifier {
  bool _isAnalyzing = false;
  bool _hasSuggestion = false;
  String? _suggestedCouponCode;
  double _discountPercent = 0.0;
  String? _suggestionTitleTr;
  String? _suggestionTitleEn;
  String? _suggestionDescTr;
  String? _suggestionDescEn;
  Timer? _analysisTimer;
  String? _lastAnalyzedCartHash;

  bool get isAnalyzing => _isAnalyzing;
  bool get hasSuggestion => _hasSuggestion;
  String? get suggestedCouponCode => _suggestedCouponCode;
  double get discountPercent => _discountPercent;
  
  String getSuggestionTitle(bool isTurkish) => isTurkish ? (_suggestionTitleTr ?? '') : (_suggestionTitleEn ?? '');
  String getSuggestionDesc(bool isTurkish) => isTurkish ? (_suggestionDescTr ?? '') : (_suggestionDescEn ?? '');

  void updateCart(CartProvider cart) {
    if (cart.items.isEmpty) {
      if (_hasSuggestion || _isAnalyzing) {
        _hasSuggestion = false;
        _isAnalyzing = false;
        _suggestedCouponCode = null;
        _lastAnalyzedCartHash = null;
        _analysisTimer?.cancel();
        notifyListeners();
      }
      return;
    }

    // Create a simple hash representation of the cart items to prevent duplicate analysis on quantity change
    final cartHash = cart.items.map((e) => '${e.product.id}_${e.quantity}').join('|');
    if (cartHash == _lastAnalyzedCartHash) return;
    _lastAnalyzedCartHash = cartHash;

    // Reset current suggestions and start fresh analysis on cart changes
    _hasSuggestion = false;
    _analysisTimer?.cancel();
    _isAnalyzing = true;
    notifyListeners();

    _analysisTimer = Timer(const Duration(milliseconds: 2000), () async {
      _analyzeCartAndGenerateCampaign(cart);
    });
  }

  Future<void> _analyzeCartAndGenerateCampaign(CartProvider cart) async {
    if (cart.items.isEmpty) {
      _isAnalyzing = false;
      notifyListeners();
      return;
    }

    // Simple rule-based AI simulation
    bool hasCoffee = false;
    bool hasMilk = false;
    bool hasSoda = false;

    for (var item in cart.items) {
      final nameLower = item.product.name.toLowerCase();
      final nameTrLower = item.product.turkishName.toLowerCase();
      
      if (nameLower.contains('coffee') || nameTrLower.contains('kahve')) {
        hasCoffee = true;
      }
      if (nameLower.contains('milk') || nameTrLower.contains('süt')) {
        hasMilk = true;
      }
      if (nameLower.contains('cola') || nameLower.contains('soda') || nameTrLower.contains('gazoz') || nameTrLower.contains('kola')) {
        hasSoda = true;
      }
    }

    String codeSuffix = (DateTime.now().millisecondsSinceEpoch % 1000).toString();
    
    if (hasCoffee) {
      _suggestedCouponCode = 'AI-COFFEE-$codeSuffix';
      _discountPercent = 0.25;
      _suggestionTitleTr = '☕ Yapay Zeka Kahve Fırsatı!';
      _suggestionTitleEn = '☕ AI Coffee Special Offer!';
      _suggestionDescTr = 'Sepetinizdeki kahveyle harika gidecek atıştırmalıklar için %25 indirim kazandınız!';
      _suggestionDescEn = 'Get 25% off snacks that go perfectly with your coffee selection!';
    } else if (hasMilk) {
      _suggestedCouponCode = 'AI-MILK-$codeSuffix';
      _discountPercent = 0.20;
      _suggestionTitleTr = '🥛 AI Özel Süt Kampanyası!';
      _suggestionTitleEn = '🥛 AI Special Milk Campaign!';
      _suggestionDescTr = 'Süt ve kahvaltılık grubunuza özel bisküvilerde geçerli %20 indirim kuponu tanımlandı!';
      _suggestionDescEn = 'Get 20% off biscuits and cookies matching your milk products!';
    } else if (hasSoda) {
      _suggestedCouponCode = 'AI-PARTY-$codeSuffix';
      _discountPercent = 0.15;
      _suggestionTitleTr = '🎉 AI Eğlence İndirimi!';
      _suggestionTitleEn = '🎉 AI Party/Snack Discount!';
      _suggestionDescTr = 'Parti sepetinize özel cips ve soslarda geçerli %15 indirim kazandınız!';
      _suggestionDescEn = 'Get 15% off dips and extra snacks matching your carbonated drinks!';
    } else {
      _suggestedCouponCode = 'AI-SPECIAL-$codeSuffix';
      _discountPercent = 0.10;
      _suggestionTitleTr = '✨ AI Kişiselleştirilmiş İndirim!';
      _suggestionTitleEn = '✨ AI Personalized Discount!';
      _suggestionDescTr = 'Mevcut sepet kompozisyonunuza özel anlık %10 indirim kazandınız!';
      _suggestionDescEn = 'Get 10% off your entire cart based on your current shopping composition!';
    }

    // Register generated coupon in database so it becomes dynamically valid!
    try {
      await DatabaseService.addCoupon(Coupon(
        code: _suggestedCouponCode!,
        discountPercent: _discountPercent,
      ));
    } catch (e) {
      debugPrint('Failed to register dynamic AI coupon: $e');
    }

    _isAnalyzing = false;
    _hasSuggestion = true;
    notifyListeners();
  }

  void dismissSuggestion() {
    _hasSuggestion = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _analysisTimer?.cancel();
    super.dispose();
  }
}
