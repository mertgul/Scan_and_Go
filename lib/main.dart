import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'providers/cart_provider.dart';
import 'providers/localization_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/connectivity_provider.dart';
import 'providers/ar_navigation_provider.dart';
import 'providers/voice_assistant_provider.dart';
import 'providers/shared_cart_provider.dart';
import 'providers/shared_list_provider.dart';
import 'providers/favorites_provider.dart';
import 'providers/currency_provider.dart';
import 'providers/ai_campaign_provider.dart';
import 'core/logging/telemetry_service.dart';
import 'core/config/app_environment.dart';
import 'data/datasources/local/local_storage_engine.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/admin_panel_screen.dart';
import 'services/system_config_service.dart';
import 'services/database_service.dart';
import 'services/notification_service.dart';
import 'services/payment_gateway_config_service.dart';
import 'services/geofence_service.dart';
import 'services/secure_storage_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_colors.dart';

import 'providers/shopping_list_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize AppEnvironment if not already set by flavor entrypoint
  if (!AppEnvironment.isInitialized) {
    const flavorStr = String.fromEnvironment('FLAVOR', defaultValue: 'dev');
    AppEnvironment.setup(AppFlavor.fromString(flavorStr));
  }
  
  // Initialize Central Telemetry and Error Boundaries
  TelemetryService.initialize();
  
  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Guvenlik: Eski SharedPreferences'daki hassas verileri
  // iOS Keychain / Android EncryptedSharedPreferences'a tasir (tek seferlik).
  await SecureStorageService.migrateFromSharedPreferences();

  // Initialize Dynamic System Config & Secrets Service
  await SystemConfigService.instance.initialize();

  // Initialize High-Performance Local Indexed Cache
  await LocalStorageEngine.initialize();
  
  // Initialize Database Service (loads products & stores)
  await DatabaseService.init();

  // Initialize Firebase Cloud Messaging & Local Notifications in background (do not block UI render)
  NotificationService.initialize().catchError((e) {
    debugPrint('NotificationService init error: $e');
  });

  // Initialize Dynamic Payment Gateways (Stripe / iyzico / PayTR / Apple Pay / Google Pay)
  PaymentGatewayConfigService.instance.initialize().catchError((e) {
    debugPrint('PaymentGatewayConfigService init error: $e');
  });

  // Start Real-Time Geofence Monitoring for nearby stores
  GeofenceService.startContinuousGeofenceMonitoring(DatabaseService.stores);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => LocalizationProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
        ChangeNotifierProvider(create: (_) => ArNavigationProvider()),
        ChangeNotifierProvider(create: (_) => VoiceAssistantProvider()),
        ChangeNotifierProvider(create: (_) => SharedCartProvider()),
        ChangeNotifierProvider(create: (_) => SharedListProvider()),
        ChangeNotifierProvider(create: (_) => FavoritesProvider()),
        ChangeNotifierProvider(create: (_) => CurrencyProvider()),
        ChangeNotifierProxyProvider<CartProvider, AICampaignProvider>(
          create: (_) => AICampaignProvider(),
          update: (_, cart, aiCampaign) {
            aiCampaign!.updateCart(cart);
            return aiCampaign;
          },
        ),
        ChangeNotifierProxyProvider<CartProvider, ShoppingListProvider>(
          create: (_) => ShoppingListProvider(),
          update: (_, cart, listProvider) {
            listProvider!.syncWithCart(cart.items);
            return listProvider;
          },
        ),
      ],
      child: const ScanAndGoApp(),
    ),
  );
}

class ScanAndGoApp extends StatelessWidget {
  const ScanAndGoApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final localization = Provider.of<LocalizationProvider>(context);
    final auth = Provider.of<AuthProvider>(context);

    final lightTheme = AppTheme.lightTheme;
    final darkTheme = AppTheme.darkTheme;

    Widget resolveHomeWidget() {
      if (auth.isLoading) {
        return Scaffold(
          body: Center(
            child: CircularProgressIndicator(
              color: AppColors.primary(themeProvider.isDarkMode),
            ),
          ),
        );
      }
      
      if (!auth.isAuthenticated) {
        return const LoginScreen();
      }

      if (auth.isAdmin) {
        return const AdminPanelScreen();
      }

      return const HomeScreen();
    }

    return MaterialApp(
      title: AppEnvironment.appName,
      debugShowCheckedModeBanner: !AppEnvironment.isProduction,
      locale: Locale(localization.locale),
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeProvider.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: mediaQuery.textScaler.clamp(
              minScaleFactor: 0.85,
              maxScaleFactor: 1.6,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: resolveHomeWidget(),
    );
  }
}
