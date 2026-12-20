import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config/app_environment.dart';
import '../services/database_service.dart';
import '../services/server_checkout_service.dart';
import 'auth/mock_auth_helper.dart';

class AuthProvider with ChangeNotifier {
  User? _firebaseUser;
  String? _role;
  String? _claimRole;
  bool _isLoading = true;
  bool _isMockAuthenticated = false;
  String? _mockUsername;
  String? _mockEmail;
  double _balance = 0.0;
  int _loyaltyPoints = 0;
  bool _isBiometricsEnabled = false;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<DocumentSnapshot>? _userSubscription;
  String? _lastWalletError;

  String? get lastWalletError => _lastWalletError;

  double get balance => _balance;
  int get loyaltyPoints => _loyaltyPoints;
  bool get isBiometricsEnabled => _isBiometricsEnabled;

  bool get isMockAuthenticated => _isMockAuthenticated;
  bool get isAuthenticated => _firebaseUser != null || _isMockAuthenticated;
  String? get username => _firebaseUser?.displayName ?? _firebaseUser?.email ?? _mockUsername ?? 'Kullanıcı';
  String? get email => _firebaseUser?.email ?? _mockEmail;
  String? get role => _role;
  bool get isLoading => _isLoading;
  bool get isAdmin => _role == 'admin' || _role == 'manager' || _role == 'staff';
  bool get isCustomer => _role == 'customer';
  String get uid => _firebaseUser?.uid ?? 'mock_user';

  AuthProvider({FirebaseAuth? auth}) {
    _loadBiometricSettings();
    try {
      _authSubscription = (auth ?? FirebaseAuth.instance).authStateChanges().listen((user) async {
        _firebaseUser = user;
        if (user != null) {
          _isMockAuthenticated = false;
          await _fetchUserRole(user.uid, user.email);
          _listenToUserDocument(user.uid);
          // Firestore kuralları kimlik doğrulaması istediğinde ilk katalog
          // yüklemesi (uygulama açılışında) boş kalabilir. Giriş tamamlandıktan
          // sonra gerçek ürünleri çekip arayüzün doğru listeyle açılmasını sağla.
          await DatabaseService.refreshCatalog();
        } else {
          if (!_isMockAuthenticated) {
            _role = null;
            _claimRole = null;
            _userSubscription?.cancel();
            _userSubscription = null;
          }
        }
        _isLoading = false;
        notifyListeners();
      });
    } catch (_) {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _authSubscription = null;
    _userSubscription?.cancel();
    _userSubscription = null;
    super.dispose();
  }

  Future<void> _loadBiometricSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _isBiometricsEnabled = prefs.getBool('biometrics_enabled') ?? false;
    notifyListeners();
  }

  Future<void> setBiometricsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('biometrics_enabled', enabled);
    _isBiometricsEnabled = enabled;
    notifyListeners();
  }

  /// Forces a token refresh to retrieve latest Custom Claims from Firebase Auth JWT.
  Future<void> refreshClaims() async {
    if (_firebaseUser != null) {
      try {
        final idTokenResult = await _firebaseUser!.getIdTokenResult(true);
        final claimRole = idTokenResult.claims?['role'] as String?;
        if (claimRole != null && claimRole.isNotEmpty) {
          _claimRole = claimRole;
          _role = claimRole;
          notifyListeners();
        }
      } catch (e) {
        if (kDebugMode) debugPrint('Error refreshing claims: $e');
      }
    }
  }

  void _listenToUserDocument(String uid) {
    _userSubscription?.cancel();
    _userSubscription = FirebaseFirestore.instance.collection('users').doc(uid).snapshots().listen((snapshot) {
      if (snapshot.exists && snapshot.data() != null) {
        final data = snapshot.data()!;
        final docRole = data['role'] as String?;
        if ((_claimRole == null || _claimRole!.isEmpty) && docRole != null && docRole.isNotEmpty) {
          _role = docRole;
        } else if (_claimRole != null && _claimRole!.isNotEmpty) {
          _role = _claimRole;
        }
        _balance = (data['balance'] ?? 0.0).toDouble();
        _loyaltyPoints = data['loyaltyPoints'] ?? 0;
        if (_isMockAuthenticated) {
          MockAuthHelper.saveBalance(_mockEmail ?? '', _balance);
          MockAuthHelper.savePoints(_mockEmail ?? '', _loyaltyPoints);
        }
        notifyListeners();
      }
    }, onError: (e) {
      if (kDebugMode) debugPrint('Error listening to user document: $e');
    });
  }

  Future<void> _fetchUserRole(String uid, String? userEmail) async {
    try {
      // 1. Firebase Auth Custom Claims (kriptografik JWT doğrulaması)
      _claimRole = null;
      if (_firebaseUser != null) {
        try {
          final idTokenResult = await _firebaseUser!.getIdTokenResult(true);
          final claimRole = idTokenResult.claims?['role'] as String?;
          if (claimRole != null && claimRole.isNotEmpty) {
            _claimRole = claimRole;
            _role = claimRole;
          }
        } catch (claimErr) {
          if (kDebugMode) debugPrint('Error getting custom claims: $claimErr');
        }
      }

      // 2. Firestore dokümanından bakiye, puan ve yedek rol alma (claim varsa claim önceliklidir)
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      if (userDoc.exists && userDoc.data() != null) {
        if (_claimRole == null || _claimRole!.isEmpty) {
          _role = (userDoc.data()!['role'] as String?) ?? _role ?? 'customer';
        }
        _balance = (userDoc.data()!['balance'] ?? 0.0).toDouble();
        _loyaltyPoints = userDoc.data()!['loyaltyPoints'] ?? 0;
      } else {
        final cleanEmail = userEmail?.trim().toLowerCase() ?? '';
        _role = _role ?? 'customer';
        _balance = 0.0;
        _loyaltyPoints = 0;
        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'uid': uid,
          'email': cleanEmail,
          'role': _role,
          'balance': _balance,
          'loyaltyPoints': _loyaltyPoints,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Error fetching user role: $e');
      _role = _role ?? 'customer';
    }
  }

  String? _lastAuthError;
  String? get lastAuthError => _lastAuthError;

  Future<bool> login(String email, String password) async {
    _lastAuthError = null;
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: email.trim(), password: password);
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('[AuthProvider] Login error: $e');
      final errStr = e.toString().toLowerCase();

      // Mock yetkilendirme dev/staging ortamında veya Firebase API kısıtlamasında devreye girer
      if (AppEnvironment.allowMockAuth &&
          (errStr.contains('configuration-not-found') || errStr.contains('operation-not-allowed') ||
           errStr.contains('no-app') || errStr.contains('invalid-api-key') ||
           errStr.contains('api-key-not-valid') || errStr.contains('api key expired') ||
           errStr.contains('api-key-expired') || errStr.contains('channel-error') ||
           errStr.contains('network-request-failed') || errStr.contains('permission-denied') ||
           errStr.contains('internal-error'))) {
        final cleanEmail = email.trim().toLowerCase();
        _role = 'customer';
        _mockUsername = cleanEmail.split('@')[0];
        _mockEmail = cleanEmail;
        _isMockAuthenticated = true;
        _balance = await MockAuthHelper.loadBalance(_mockEmail!);
        _loyaltyPoints = await MockAuthHelper.loadPoints(_mockEmail!);
        _mockUsername = await MockAuthHelper.loadName(_mockEmail!, _mockUsername!);
        final mockUid = 'mock_${cleanEmail.replaceAll('@', '_').replaceAll('.', '_')}';
        await MockAuthHelper.registerMockUser(mockUid: mockUid, email: cleanEmail, username: _mockUsername!, role: _role!, balance: _balance, loyaltyPoints: _loyaltyPoints);
        _listenToUserDocument(mockUid);
        notifyListeners();
        return true;
      }

      if (e is FirebaseAuthException) {
        if (e.code == 'user-not-found') {
          _lastAuthError = 'Bu e-posta ile kayıtlı kullanıcı bulunamadı. Lütfen kayıt olun.';
        } else if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
          _lastAuthError = 'E-posta veya şifre hatalı.';
        } else if (e.code == 'invalid-email') {
          _lastAuthError = 'Geçersiz bir e-posta adresi girdiniz.';
        } else if (e.code == 'user-disabled') {
          _lastAuthError = 'Bu hesap askıya alınmış.';
        } else if (e.code == 'too-many-requests') {
          _lastAuthError = 'Çok fazla başarısız deneme yapıldı. Lütfen biraz bekleyin.';
        } else {
          _lastAuthError = e.message ?? 'Giriş yapılamadı.';
        }
      } else {
        _lastAuthError = e.toString();
      }
      return false;
    }
  }

  Future<bool> signUp(String email, String password, String name) async {
    _lastAuthError = null;
    try {
      final cleanEmail = email.trim().toLowerCase();
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: cleanEmail, password: password);
      await cred.user?.updateDisplayName(name.trim());
      const userRole = 'customer';

      try {
        await FirebaseFirestore.instance.collection('users').doc(cred.user!.uid).set({
          'uid': cred.user!.uid,
          'email': cleanEmail,
          'displayName': name.trim(),
          'role': userRole,
          'loyaltyPoints': 0,
          'balance': 0.0,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (firestoreErr) {
        if (kDebugMode) {
          debugPrint('[AuthProvider] Firestore kullanıcı profili oluşturulamadı (Offline fallback kullanılacak): $firestoreErr');
        }
      }

      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('[AuthProvider] SignUp error: $e');
      final errStr = e.toString().toLowerCase();

      // Eğer e-posta zaten kayıtlıysa kullanıcıyı otomatik giriş yaptırmayı dene
      if (e is FirebaseAuthException && e.code == 'email-already-in-use') {
        try {
          final loginOk = await login(email, password);
          if (loginOk) return true;
        } catch (_) {}
        _lastAuthError = 'Bu e-posta adresi zaten kayıtlı. Lütfen giriş yapın.';
        return false;
      }

      // Mock yetkilendirme desteği (Dev/Staging ve Firebase bağlantı hataları)
      if (AppEnvironment.allowMockAuth &&
          (errStr.contains('configuration-not-found') || errStr.contains('operation-not-allowed') ||
           errStr.contains('no-app') || errStr.contains('invalid-api-key') ||
           errStr.contains('api-key-not-valid') || errStr.contains('api key expired') ||
           errStr.contains('api-key-expired') || errStr.contains('channel-error') ||
           errStr.contains('network-request-failed') || errStr.contains('permission-denied') ||
           errStr.contains('internal-error'))) {
        final cleanEmail = email.trim().toLowerCase();
        _role = 'customer';
        _mockUsername = name.trim();
        _mockEmail = cleanEmail;
        _isMockAuthenticated = true;
        await MockAuthHelper.saveName(_mockEmail!, _mockUsername!);
        _balance = 0.0;
        _loyaltyPoints = 0;
        await MockAuthHelper.saveBalance(_mockEmail!, _balance);
        await MockAuthHelper.savePoints(_mockEmail!, _loyaltyPoints);
        final mockUid = 'mock_${cleanEmail.replaceAll('@', '_').replaceAll('.', '_')}';
        await MockAuthHelper.registerMockUser(mockUid: mockUid, email: cleanEmail, username: _mockUsername!, role: _role!, balance: _balance, loyaltyPoints: _loyaltyPoints);
        _listenToUserDocument(mockUid);
        notifyListeners();
        return true;
      }

      if (e is FirebaseAuthException) {
        if (e.code == 'weak-password') {
          _lastAuthError = 'Şifre çok zayıf. En az 6 karakter giriniz.';
        } else if (e.code == 'invalid-email') {
          _lastAuthError = 'Geçersiz bir e-posta adresi girdiniz.';
        } else {
          _lastAuthError = e.message ?? 'Kayıt olunamadı.';
        }
      } else {
        _lastAuthError = e.toString();
      }
      return false;
    }
  }

  Future<bool> loginWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) return false;
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final UserCredential userCred = await FirebaseAuth.instance.signInWithCredential(credential);
      final user = userCred.user;
      if (user != null) {
        await _fetchUserRole(user.uid, user.email);
        if (user.displayName == null || user.displayName!.isEmpty) {
          await user.updateDisplayName(googleUser.displayName);
        }
      }
      return true;
    } catch (e) {
      final errStr = e.toString().toLowerCase();
      if (!AppEnvironment.allowMockAuth) {
        return false;
      }
      if (errStr.contains('configuration-not-found') || errStr.contains('operation-not-allowed') ||
          errStr.contains('no-app') || errStr.contains('invalid-api-key') ||
          errStr.contains('api-key-not-valid') || errStr.contains('channel-error') ||
          errStr.contains('network-request-failed')) {
        _role = 'customer';
        _mockUsername = 'Google User';
        _mockEmail = 'googleuser@demo.com';
        _isMockAuthenticated = true;
        notifyListeners();
        return true;
      }
      return false;
    }
  }

  Future<bool> resetPassword(String email) async {
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<void> loginQuick(String role) async {
    debugPrint('loginQuick has been disabled in secure mode.');
  }

  Future<void> logout() async {
    _userSubscription?.cancel();
    _userSubscription = null;
    try {
      final isGoogle = FirebaseAuth.instance.currentUser?.providerData.any((p) => p.providerId == 'google.com') ?? false;
      await FirebaseAuth.instance.signOut();
      if (isGoogle) await GoogleSignIn().signOut();
    } catch (_) {}
    _role = null;
    _claimRole = null;
    _firebaseUser = null;
    _isMockAuthenticated = false;
    _mockUsername = null;
    _mockEmail = null;
    _balance = 0.0;
    _loyaltyPoints = 0;
    _lastAuthError = null;
    _lastWalletError = null;
    notifyListeners();
  }

  Future<void> updateProfileName(String newName) async {
    final cleanName = newName.trim();
    if (cleanName.isEmpty) return;
    _mockUsername = cleanName;
    if (_firebaseUser != null) {
      await _firebaseUser!.updateDisplayName(cleanName);
      await FirebaseFirestore.instance.collection('users').doc(_firebaseUser!.uid).update({'displayName': cleanName});
    }
    if (_isMockAuthenticated) {
      await MockAuthHelper.saveName(_mockEmail!, _mockUsername!);
    }
    notifyListeners();
  }

  Future<void> updateDisplayName(String name) => updateProfileName(name);

  Future<void> updateBalance(double newBalance) async {
    if (!AppEnvironment.isDevelopment) {
      if (kDebugMode) {
        debugPrint('[AuthProvider] Direct client updateBalance blocked outside Dev mode.');
      }
      return;
    }
    _balance = newBalance;
    if (_firebaseUser != null) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(_firebaseUser!.uid).update({'balance': _balance});
      } catch (_) {}
    }
    if (_isMockAuthenticated) {
      await MockAuthHelper.saveBalance(_mockEmail!, _balance);
    }
    notifyListeners();
  }

  Future<bool> addBalance(double amount, {String? providerId}) async {
    _lastWalletError = null;
    if (amount <= 0) {
      _lastWalletError = 'Geçerli bir yükleme tutarı giriniz.';
      return false;
    }
    if (!AppEnvironment.isDevelopment) {
      try {
        if (providerId != null && providerId.isNotEmpty) {
          final session = await ServerCheckoutService.createPaymentSession(
            provider: providerId,
            purpose: 'wallet_topup',
            topUpAmount: amount,
            explicitUserId: uid,
          );
          final verification = await ServerCheckoutService.verifyAndCompletePayment(
            sessionId: session.sessionId,
            explicitUserId: uid,
          );
          if (verification.success && verification.newBalance != null) {
            _balance = verification.newBalance!;
            notifyListeners();
            return true;
          }
        }
        final newBal = await ServerCheckoutService.topUpWallet(amount: amount);
        _balance = newBal;
        notifyListeners();
        return true;
      } catch (e) {
        _lastWalletError = e.toString().replaceAll('Exception: ', '').trim();
        if (kDebugMode) {
          debugPrint('[AuthProvider] Direct client addBalance restricted. Server top-up fallback: $e');
        }
        notifyListeners();
        return false;
      }
    }
    _balance += amount;
    if (_firebaseUser != null) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(_firebaseUser!.uid).update({'balance': _balance});
      } catch (_) {}
    }
    if (_isMockAuthenticated) {
      await MockAuthHelper.saveBalance(_mockEmail!, _balance);
    }
    notifyListeners();
    return true;
  }

  Future<bool> spendBalance(double amount) async {
    if (amount <= 0 || _balance < amount) return false;
    if (!AppEnvironment.isDevelopment) {
      if (kDebugMode) {
        debugPrint('[AuthProvider] Direct client spendBalance blocked outside Dev mode.');
      }
      return false;
    }
    _balance -= amount;
    if (_firebaseUser != null) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(_firebaseUser!.uid).update({'balance': _balance});
      } catch (_) {}
    }
    if (_isMockAuthenticated) {
      await MockAuthHelper.saveBalance(_mockEmail!, _balance);
    }
    notifyListeners();
    return true;
  }

  Future<bool> changePassword(String currentPassword, String newPassword) async {
    if (_firebaseUser != null) {
      final email = _firebaseUser!.email;
      if (email == null) return false;
      AuthCredential credential = EmailAuthProvider.credential(email: email, password: currentPassword);
      await _firebaseUser!.reauthenticateWithCredential(credential);
      await _firebaseUser!.updatePassword(newPassword);
      return true;
    } else if (_isMockAuthenticated) {
      await Future.delayed(const Duration(milliseconds: 600));
      return true;
    }
    return false;
  }
}
