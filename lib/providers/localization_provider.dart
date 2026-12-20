import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/storage_service.dart';
import 'localization/localized_values.dart';

class LocalizationProvider with ChangeNotifier {
  String _locale = 'tr';

  String get locale => _locale;
  bool get isTurkish => _locale == 'tr';

  LocalizationProvider() {
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    try {
      final savedLang = await StorageService.getLanguage();
      if (savedLang != null) {
        _locale = savedLang;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> setLanguage(String languageCode) async {
    _locale = languageCode;
    notifyListeners();
    try {
      await StorageService.saveLanguage(languageCode);
    } catch (_) {}
  }

  void toggleLanguage() {
    setLanguage(_locale == 'tr' ? 'en' : 'tr');
  }

  String translate(String key, {Map<String, String>? params}) {
    String text = LocalizedValues.localizedValues[_locale]?[key] ??
        LocalizedValues.localizedValues['en']?[key] ??
        LocalizedValues.localizedValues['tr']?[key] ??
        key;
    if (params != null) {
      params.forEach((paramKey, paramVal) {
        text = text.replaceAll('{$paramKey}', paramVal);
      });
    }
    return text;
  }
}

extension LocalizationExtension on BuildContext {
  LocalizationProvider get loc => Provider.of<LocalizationProvider>(this, listen: false);
  LocalizationProvider get watchLoc => Provider.of<LocalizationProvider>(this);
  String tr(String key, {Map<String, String>? params}) =>
      Provider.of<LocalizationProvider>(this, listen: false).translate(key, params: params);
}
