import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Dış API istek sınırı aşıldığında fırlatılan hata.
///
/// Çağıran taraf [retryAfter] süresini kullanıcıya göstererek
/// gereksiz yeniden denemeleri engelleyebilir.
class RateLimitExceededException implements Exception {
  final String message;
  final Duration retryAfter;

  const RateLimitExceededException(
    this.message, {
    this.retryAfter = Duration.zero,
  });

  @override
  String toString() => 'RateLimitExceededException: $message';
}

/// Token bucket (jeton kovası) tabanlı istek sınırlayıcı.
///
/// Kısa süreli patlamalara [capacity] kadar izin verir; ardından her
/// [refillInterval] süresinde [refillTokens] jeton yenilenir. Böylece hem
/// ani istek patlamaları hem de dakika başına toplam istek sayısı kontrol
/// altında tutulur.
class TokenBucketRateLimiter {
  final int capacity;
  final Duration refillInterval;
  final int refillTokens;
  final DateTime Function() _clock;

  double _tokens;
  DateTime _lastRefill;

  TokenBucketRateLimiter({
    required this.capacity,
    required this.refillInterval,
    this.refillTokens = 1,
    DateTime Function()? clock,
  })  : assert(capacity > 0),
        assert(refillInterval > Duration.zero),
        assert(refillTokens > 0),
        _clock = clock ?? DateTime.now,
        _tokens = capacity.toDouble(),
        _lastRefill = (clock ?? DateTime.now)();

  /// Kullanılabilir jeton sayısı (kısmi jetonlar dahil).
  double get availableTokens {
    _refill();
    return _tokens;
  }

  /// Yeni bir istek için jeton ayırmayı dener.
  ///
  /// Başarılıysa `true`, jeton yoksa `false` döner.
  bool tryAcquire([int tokens = 1]) {
    if (tokens <= 0) return true;
    _refill();
    if (_tokens + 1e-9 < tokens) return false;
    _tokens -= tokens;
    return true;
  }

  /// Jeton yoksa [RateLimitExceededException] fırlatır.
  void acquire([int tokens = 1]) {
    if (!tryAcquire(tokens)) {
      throw RateLimitExceededException(
        'İstek sınırı aşıldı. Lütfen kısa bir süre sonra tekrar deneyin.',
        retryAfter: retryAfter(tokens),
      );
    }
  }

  /// İstenen jeton sayısı için gereken tahmini bekleme süresi.
  Duration retryAfter([int tokens = 1]) {
    _refill();
    final missing = tokens - _tokens;
    if (missing <= 0) return Duration.zero;
    final intervals = (missing / refillTokens).ceil();
    return Duration(
      microseconds: intervals * refillInterval.inMicroseconds,
    );
  }

  void _refill() {
    final now = _clock();
    final elapsedMicros = now.difference(_lastRefill).inMicroseconds;
    if (elapsedMicros <= 0) return;

    final intervalMicros = refillInterval.inMicroseconds;
    final wholeIntervals = elapsedMicros ~/ intervalMicros;
    if (wholeIntervals <= 0) return;

    _tokens = math.min(
      capacity.toDouble(),
      _tokens + (wholeIntervals * refillTokens),
    );
    _lastRefill = _lastRefill.add(
      Duration(microseconds: wholeIntervals * intervalMicros),
    );
  }
}

/// Uygulama genelinde kullanılan dış servis limitleri.
///
/// - OpenFoodFacts: dakikada en fazla 6 istek (3 jetonluk ani patlama).
/// - Kur servisi: dakikada en fazla 2 istek.
class ApiRateLimiters {
  ApiRateLimiters._();

  static final TokenBucketRateLimiter openFoodFacts = TokenBucketRateLimiter(
    capacity: 3,
    refillInterval: const Duration(seconds: 10),
  );

  static final TokenBucketRateLimiter exchangeRates = TokenBucketRateLimiter(
    capacity: 2,
    refillInterval: const Duration(minutes: 1),
  );
}

/// Sınırlayıcıdan geçen güvenli HTTP GET isteği.
///
/// Sunucu `429 Too Many Requests` döndürürse [RateLimitExceededException]
/// fırlatır ve `Retry-After` başlığını yorumlar.
Future<http.Response> rateLimitedGet({
  required TokenBucketRateLimiter limiter,
  required Uri uri,
  Duration timeout = const Duration(seconds: 8),
  Map<String, String>? headers,
}) async {
  if (!limiter.tryAcquire()) {
    throw RateLimitExceededException(
      'Dış servis istek sınırı aşıldı. Lütfen biraz bekleyip tekrar deneyin.',
      retryAfter: limiter.retryAfter(),
    );
  }

  final response = await http.get(uri, headers: headers).timeout(timeout);

  if (response.statusCode == 429) {
    final retryAfter = _parseRetryAfter(response.headers['retry-after']);
    throw RateLimitExceededException(
      'Dış servis geçici olarak istek kabul etmiyor (429). '
      'Lütfen ${retryAfter.inSeconds.clamp(1, 60)} saniye sonra tekrar deneyin.',
      retryAfter: retryAfter,
    );
  }

  return response;
}

Duration _parseRetryAfter(String? headerValue) {
  if (headerValue == null || headerValue.trim().isEmpty) {
    return const Duration(seconds: 30);
  }

  final seconds = int.tryParse(headerValue.trim());
  if (seconds != null && seconds > 0) {
    return Duration(seconds: seconds.clamp(1, 3600));
  }

  try {
    final date = DateTime.parse(headerValue);
    final diff = date.difference(DateTime.now());
    if (diff > Duration.zero) return diff;
  } catch (e) {
    debugPrint('Retry-After başlığı yorumlanamadı: $e');
  }

  return const Duration(seconds: 30);
}
