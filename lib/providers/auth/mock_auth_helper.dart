import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/mock_auth_service.dart';

class MockAuthHelper {
  static Future<double> loadBalance(String email) async {
    return MockAuthService.loadBalance(email);
  }

  static Future<void> saveBalance(String email, double balance) async {
    await MockAuthService.saveBalance(email, balance);
  }

  static Future<String> loadName(String email, String defaultName) async {
    return MockAuthService.loadName(email, defaultName);
  }

  static Future<void> saveName(String email, String name) async {
    await MockAuthService.saveName(email, name);
  }

  static Future<int> loadPoints(String email) async {
    return MockAuthService.loadPoints(email);
  }

  static Future<void> savePoints(String email, int points) async {
    await MockAuthService.savePoints(email, points);
  }

  static Future<void> registerMockUser({
    required String mockUid,
    required String email,
    required String username,
    required String role,
    required double balance,
    int loyaltyPoints = 0,
  }) async {
    final userDocRef = FirebaseFirestore.instance.collection('users').doc(mockUid);
    DocumentSnapshot<Map<String, dynamic>>? docSnap;
    try {
      docSnap = await userDocRef.get();
    } catch (_) {}
    if (docSnap == null || !docSnap.exists) {
      await userDocRef.set({
        'uid': mockUid,
        'email': email,
        'displayName': username,
        'role': role,
        'balance': balance,
        'loyaltyPoints': loyaltyPoints,
        'createdAt': FieldValue.serverTimestamp(),
      }).catchError((e) => debugPrint('Error registering mock user in Firestore: $e'));
    }
  }
}
