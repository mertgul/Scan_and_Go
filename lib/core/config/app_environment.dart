/// Uygulama ortamları (Flavors)
enum AppFlavor {
  dev,
  staging,
  prod;

  static AppFlavor fromString(String value) {
    switch (value.toLowerCase().trim()) {
      case 'prod':
      case 'production':
        return AppFlavor.prod;
      case 'staging':
        return AppFlavor.staging;
      case 'dev':
      case 'development':
      default:
        return AppFlavor.dev;
    }
  }
}

/// Uygulama ortam yapılandırması (Flavor Config & Environment).
/// Canlı (prod) ve test (dev/staging) ortamlarının davranışlarını merkezi olarak yönetir.
class AppEnvironment {
  static AppFlavor _flavor = AppFlavor.dev;
  static bool _isInitialized = false;

  static AppFlavor get flavor => _flavor;
  static bool get isInitialized => _isInitialized;

  static bool get isDevelopment => _flavor == AppFlavor.dev;
  static bool get isStaging => _flavor == AppFlavor.staging;
  static bool get isProduction => _flavor == AppFlavor.prod;

  /// Ortama göre görünen uygulama adı
  static String get appName {
    switch (_flavor) {
      case AppFlavor.dev:
        return 'Scan & Go (Dev)';
      case AppFlavor.staging:
        return 'Scan & Go (Staging)';
      case AppFlavor.prod:
        return 'Scan & Go';
    }
  }

  /// Mock özelliklerin aktif olup olmadığı (Üretimde KESİNLİKLE false)
  static bool get isMockEnabled => _flavor != AppFlavor.prod;

  /// Mock / sahte kullanıcı ile yetkilendirme izni (Üretimde kapalı)
  static bool get allowMockAuth => _flavor != AppFlavor.prod;

  /// Hızlı test çipleri ve barkod simülasyon butonlarının görünürlüğü (Üretimde kapalı)
  static bool get showQuickTestChips => _flavor != AppFlavor.prod;

  /// Ortamı başlatır ve kilitler
  static void setup(AppFlavor flavor) {
    _flavor = flavor;
    _isInitialized = true;
  }

  /// Testler için ortamı sıfırlama metodu
  static void resetForTesting([AppFlavor flavor = AppFlavor.dev]) {
    _flavor = flavor;
    _isInitialized = true;
  }
}
