import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../models/store.dart';
import '../core/logging/telemetry_service.dart';
import 'notification_service.dart';

class GeofenceService {
  // Store notification cooldown map: storeId -> last notification timestamp
  static final Map<String, DateTime> _lastNotifiedTimes = {};
  
  // Cooldown duration to prevent duplicate notifications (default: 30 minutes)
  static const Duration notificationCooldown = Duration(minutes: 30);

  // Position stream subscription for active real-time geofence tracking
  static StreamSubscription<Position>? _positionSubscription;

  /// Check location permissions and get current GPS position
  static Future<Position?> getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('Location services are disabled.');
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          debugPrint('Location permissions are denied.');
          return null;
        }
      }
      
      if (permission == LocationPermission.deniedForever) {
        debugPrint('Location permissions are permanently denied.');
        return null;
      } 

      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 5),
      );
    } catch (e) {
      debugPrint('Error getting current location: $e');
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  /// Calculate distance between user and store in meters
  static double getDistanceToStore(Position position, Store store) {
    return Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      store.latitude,
      store.longitude,
    );
  }

  /// Check if user is physically inside any store's geofence
  static Store? findActiveGeofencedStore(Position position, List<Store> stores) {
    for (var store in stores) {
      double distance = getDistanceToStore(position, store);
      debugPrint('Geofence check: distance to ${store.name} is ${distance.toStringAsFixed(1)} meters (Limit: ${store.radiusInMeters}m)');
      if (distance <= store.radiusInMeters) {
        return store;
      }
    }
    return null;
  }

  /// Evaluate user position against all stores and trigger geofence push notification
  static Future<void> checkAndTriggerGeofenceNotifications(Position position, List<Store> stores) async {
    final now = DateTime.now();

    for (var store in stores) {
      final distance = getDistanceToStore(position, store);
      if (distance <= store.radiusInMeters) {
        final lastNotified = _lastNotifiedTimes[store.id];
        final isCooldownActive = lastNotified != null && now.difference(lastNotified) < notificationCooldown;

        if (!isCooldownActive) {
          _lastNotifiedTimes[store.id] = now;
          await _triggerStoreWelcomeNotification(store, distance: distance);
        } else {
          debugPrint('Geofence: Inside ${store.name}, but notification is on cooldown until ${lastNotified.add(notificationCooldown)}');
        }
      }
    }
  }

  /// Triggers the required prompt notification for entering a store geofence
  static Future<void> _triggerStoreWelcomeNotification(Store store, {double? distance}) async {
    final title = '🏪 ${store.name} Mağazamıza hoş geldiniz!';
    final body = 'Bugünkü özel indirimleri keşfedin.';

    debugPrint('🔔 Geofence Triggered: $title - $body');

    // 1. Show local instant heads-up push notification
    await NotificationService.showNotification(
      id: store.id.hashCode,
      title: title,
      body: body,
      payload: jsonEncode({
        'type': 'geofence_welcome',
        'storeId': store.id,
        'storeName': store.name,
        'timestamp': DateTime.now().toIso8601String(),
      }),
    );

    // 2. Subscribe user to FCM topic for this store's real-time deals
    await NotificationService.subscribeToStore(store.id);

    // 3. Log telemetry event
    TelemetryService.logAnalytics('geofence_entry_notification_sent', parameters: {
      'storeId': store.id,
      'storeName': store.name,
      'distance': distance ?? 0.0,
    });
  }

  /// Simulates entering a store's geofence (useful for testing, demos, or web/emulator)
  static Future<void> simulateGeofenceEntry(Store store) async {
    debugPrint('Simulating geofence entry for store: ${store.name}');
    _lastNotifiedTimes[store.id] = DateTime.now();
    await _triggerStoreWelcomeNotification(store, distance: 0.0);
  }

  /// Starts continuous real-time geofence tracking via Geolocator position stream
  static void startContinuousGeofenceMonitoring(List<Store> stores) {
    if (_positionSubscription != null) return;

    try {
      const locationSettings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // Check every 10 meters moved
      );

      _positionSubscription = Geolocator.getPositionStream(locationSettings: locationSettings).listen(
        (Position position) {
          checkAndTriggerGeofenceNotifications(position, stores);
        },
        onError: (e) {
          debugPrint('Geofence position stream error: $e');
        },
      );

      debugPrint('Continuous Geofence monitoring started with ${stores.length} stores.');
    } catch (e) {
      debugPrint('Failed to start geofence position stream: $e');
    }
  }

  /// Stops continuous geofence monitoring
  static void stopContinuousGeofenceMonitoring() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
    debugPrint('Continuous Geofence monitoring stopped.');
  }

  /// Reset cooldown timer for testing purposes
  static void resetCooldowns() {
    _lastNotifiedTimes.clear();
  }
}
