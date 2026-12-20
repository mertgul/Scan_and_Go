import 'core/config/app_environment.dart';
import 'main.dart' as app;

/// Geliştirme Ortamı Giriş Noktası (Dev Flavor Entrypoint)
/// Çalıştırma: flutter run -t lib/main_dev.dart --flavor dev
void main() async {
  AppEnvironment.setup(AppFlavor.dev);
  await app.main();
}
