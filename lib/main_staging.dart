import 'core/config/app_environment.dart';
import 'main.dart' as app;

/// Test & Ön Canlı Ortamı Giriş Noktası (Staging Flavor Entrypoint)
/// Çalıştırma: flutter run -t lib/main_staging.dart --flavor staging
void main() async {
  AppEnvironment.setup(AppFlavor.staging);
  await app.main();
}
