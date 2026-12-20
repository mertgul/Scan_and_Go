import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/network/rate_limiter.dart';

class CurrencyProvider with ChangeNotifier {
  String _selectedCurrency = 'TRY';
  final Map<String, double> _rates = {
    'TRY': 1.0,
    'USD': 0.029,
    'EUR': 0.027,
    'GBP': 0.023,
  };

  String get selectedCurrency => _selectedCurrency;
  Map<String, double> get rates => _rates;

  CurrencyProvider() {
    _loadCurrencySettings();
  }

  Future<void> _loadCurrencySettings() async {
    final prefs = await SharedPreferences.getInstance();
    _selectedCurrency = prefs.getString('selected_currency') ?? 'TRY';

    // Load cached rates if available
    final cachedUsd = prefs.getDouble('rate_USD');
    final cachedEur = prefs.getDouble('rate_EUR');
    final cachedGbp = prefs.getDouble('rate_GBP');
    if (cachedUsd != null) _rates['USD'] = cachedUsd;
    if (cachedEur != null) _rates['EUR'] = cachedEur;
    if (cachedGbp != null) _rates['GBP'] = cachedGbp;

    notifyListeners();
    fetchRates(); // fetch latest rates in background
  }

  Future<void> fetchRates() async {
    try {
      final response = await rateLimitedGet(
        limiter: ApiRateLimiters.exchangeRates,
        uri: Uri.parse('https://open.er-api.com/v6/latest/TRY'),
        timeout: const Duration(seconds: 5),
        headers: const {'Accept': 'application/json'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['result'] == 'success' && data['rates'] != null) {
          final ratesData = data['rates'];
          _rates['USD'] = (ratesData['USD'] ?? _rates['USD']).toDouble();
          _rates['EUR'] = (ratesData['EUR'] ?? _rates['EUR']).toDouble();
          _rates['GBP'] = (ratesData['GBP'] ?? _rates['GBP']).toDouble();

          // Cache rates
          final prefs = await SharedPreferences.getInstance();
          await prefs.setDouble('rate_USD', _rates['USD']!);
          await prefs.setDouble('rate_EUR', _rates['EUR']!);
          await prefs.setDouble('rate_GBP', _rates['GBP']!);

          notifyListeners();
        }
      }
    } on RateLimitExceededException catch (e) {
      // Limit aşıldığında mevcut önbellek kurları korunur; kullanıcıya
      // kesinti yansıtılmaz, yalnızca teşhis logu düşülür.
      debugPrint('Exchange rate isteği sınırlandı: ${e.message} '
          '(yeniden deneme: ${e.retryAfter.inSeconds}s)');
    } catch (e) {
      debugPrint('Failed to fetch real-time exchange rates: $e');
    }
  }

  Future<void> setCurrency(String currencyCode) async {
    if (!_rates.containsKey(currencyCode)) return;
    _selectedCurrency = currencyCode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_currency', currencyCode);
    notifyListeners();
  }

  double convert(double amountTry) {
    final rate = _rates[_selectedCurrency] ?? 1.0;
    return amountTry * rate;
  }

  String format(double amountTry) {
    final converted = convert(amountTry);
    final valueStr = converted.toStringAsFixed(2);
    switch (_selectedCurrency) {
      case 'USD':
        return '\$ $valueStr';
      case 'EUR':
        return '€ $valueStr';
      case 'GBP':
        return '£ $valueStr';
      case 'TRY':
      default:
        return '$valueStr ₺';
    }
  }

  /// Context üzerinde [CurrencyProvider] varsa formatlar, yoksa TRY fallback döner.
  static String formatFromContext(BuildContext context, double amountTry) {
    try {
      return Provider.of<CurrencyProvider>(context).format(amountTry);
    } catch (_) {
      return '${amountTry.toStringAsFixed(2)} TL';
    }
  }
}
