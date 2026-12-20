import 'dart:async';
import 'package:flutter/foundation.dart';

enum LogLevel { debug, info, warning, error, security, analytics }

class TelemetryLogEntry {
  final DateTime timestamp;
  final LogLevel level;
  final String tag;
  final String message;
  final Object? error;
  final StackTrace? stackTrace;
  final Map<String, dynamic>? metadata;

  TelemetryLogEntry({
    required this.timestamp,
    required this.level,
    required this.tag,
    required this.message,
    this.error,
    this.stackTrace,
    this.metadata,
  });

  Map<String, dynamic> toJson() {
    return {
      'timestamp': timestamp.toIso8601String(),
      'level': level.name.toUpperCase(),
      'tag': tag,
      'message': message,
      'error': error?.toString(),
      'stackTrace': stackTrace?.toString(),
      'metadata': metadata,
    };
  }

  @override
  String toString() {
    final errStr = error != null ? ' | Error: $error' : '';
    return '[${timestamp.toIso8601String()}] [${level.name.toUpperCase()}] [$tag] $message$errStr';
  }
}

/// Merkezi Telemetri, Hata Takip ve Loglama Servisi (Clean Architecture - Core)
class TelemetryService {
  static final List<TelemetryLogEntry> _logs = [];
  static const int _maxLogBufferSize = 250;
  static bool _initialized = false;

  static final StreamController<TelemetryLogEntry> _logStreamController =
      StreamController<TelemetryLogEntry>.broadcast();

  static Stream<TelemetryLogEntry> get logStream => _logStreamController.stream;
  static List<TelemetryLogEntry> get logs => List.unmodifiable(_logs);

  /// Global Flutter ve Dart asenkron hata yakalayıcılarını başlatır.
  static void initialize() {
    if (_initialized) return;
    _initialized = true;

    // Flutter UI Framework hatalarını yakalar
    FlutterError.onError = (FlutterErrorDetails details) {
      logError(
        'FlutterFramework',
        details.exceptionAsString(),
        error: details.exception,
        stackTrace: details.stack,
      );
      FlutterError.presentError(details);
    };

    // Platform ve Dart Zone seviyesindeki yakalanmamış asenkron hatalar
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      logError('PlatformDispatcher', 'Uncaught Async Error: $error', error: error, stackTrace: stack);
      return true;
    };

    logInfo('TelemetryService', 'Merkezi Telemetri ve Hata İzleme Sistemi Başlatıldı.');
  }

  static final RegExp _sensitiveKeyPattern = RegExp(
    r'token|secret|password|qr|api[_-]?key|authorization|bearer|nonce|cvv|card|pin',
    caseSensitive: false,
  );

  static Map<String, dynamic>? _sanitizeMetadata(Map<String, dynamic>? metadata) {
    if (metadata == null) return null;
    final sanitized = <String, dynamic>{};
    metadata.forEach((key, value) {
      if (_sensitiveKeyPattern.hasMatch(key)) {
        sanitized[key] = '[REDACTED]';
      } else if (value is String && (value.contains('SG_GATE_v2|') || value.startsWith('Bearer '))) {
        sanitized[key] = '[REDACTED]';
      } else {
        sanitized[key] = value;
      }
    });
    return sanitized;
  }

  static void log(
    LogLevel level,
    String tag,
    String message, {
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? metadata,
  }) {
    final entry = TelemetryLogEntry(
      timestamp: DateTime.now(),
      level: level,
      tag: tag,
      message: message,
      error: error,
      stackTrace: stackTrace,
      metadata: _sanitizeMetadata(metadata),
    );

    if (_logs.length >= _maxLogBufferSize) {
      _logs.removeAt(0);
    }
    _logs.add(entry);
    _logStreamController.add(entry);

    if (kDebugMode) {
      debugPrint(entry.toString());
    }
  }

  static void logDebug(String tag, String message, {Map<String, dynamic>? metadata}) {
    log(LogLevel.debug, tag, message, metadata: metadata);
  }

  static void logInfo(String tag, String message, {Map<String, dynamic>? metadata}) {
    log(LogLevel.info, tag, message, metadata: metadata);
  }

  static void logWarning(String tag, String message, {Object? error, Map<String, dynamic>? metadata}) {
    log(LogLevel.warning, tag, message, error: error, metadata: metadata);
  }

  static void logError(
    String tag,
    String message, {
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? metadata,
  }) {
    log(LogLevel.error, tag, message, error: error, stackTrace: stackTrace, metadata: metadata);
  }

  static void logSecurity(String tag, String message, {Map<String, dynamic>? metadata}) {
    log(LogLevel.security, tag, message, metadata: metadata);
  }

  static void logAnalytics(String eventName, {Map<String, dynamic>? parameters}) {
    log(LogLevel.analytics, 'Analytics', eventName, metadata: parameters);
  }

  /// Log tamponunu temizler.
  static void clearLogs() {
    _logs.clear();
  }

  /// Sorun giderme amacıyla son logları metin olarak dışa aktarır.
  static String exportDiagnosticLogs() {
    return _logs.map((e) => e.toString()).join('\n');
  }
}
