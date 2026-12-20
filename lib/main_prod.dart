import 'core/config/app_environment.dart';
import 'main.dart' as app;

/// Üretim & Canlı Ortam Giriş Noktası (Production Flavor Entrypoint)
/// Mock sınıflar, sahte oturum açma ve hızlı test butonları bu ortamda tamamen devre dışıdır.
/// Çalıştırma: flutter run -t lib/main_prod.dart --flavor prod --release
void main() async {
  AppEnvironment.setup(AppFlavor.prod);
  await app.main();
}
