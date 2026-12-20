import 'package:shared_preferences/shared_preferences.dart';

/// Test ve Geliştirme (Dev/Staging) ortamlarında kullanıcı cüzdan ve puan simülasyonu.
/// Canlı (Production) ortamda çağrılmamalıdır.
class MockAuthService {
  static Future<double> loadBalance(String email) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble('mock_balance_$email') ?? 0.0;
  }

  static Future<void> saveBalance(String email, double balance) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('mock_balance_$email', balance);
  }

  static Future<String> loadName(String email, String defaultName) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('mock_name_$email') ?? defaultName;
  }

  static Future<void> saveName(String email, String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('mock_name_$email', name);
  }

  static Future<int> loadPoints(String email) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('mock_points_$email') ?? 0;
  }

  static Future<void> savePoints(String email, int points) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('mock_points_$email', points);
  }
}
