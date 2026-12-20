import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/core/network/rate_limiter.dart';

void main() {
  group('TokenBucketRateLimiter', () {
    test('kapasite kadar isteğe izin verir, sonrasını reddeder', () {
      var now = DateTime(2026, 1, 1, 12, 0, 0);
      final limiter = TokenBucketRateLimiter(
        capacity: 3,
        refillInterval: const Duration(seconds: 10),
        clock: () => now,
      );

      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.tryAcquire(), isFalse);
    });

    test('yenileme aralığında jetonları kademeli olarak doldurur', () {
      var now = DateTime(2026, 1, 1, 12, 0, 0);
      final limiter = TokenBucketRateLimiter(
        capacity: 2,
        refillInterval: const Duration(seconds: 5),
        clock: () => now,
      );

      expect(limiter.tryAcquire(2), isTrue);
      expect(limiter.tryAcquire(), isFalse);

      now = now.add(const Duration(seconds: 5));
      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.tryAcquire(), isFalse);

      // Kapasiteyi aşan yenileme jetonları biriktirilmez.
      now = now.add(const Duration(minutes: 5));
      expect(limiter.availableTokens, 2);
      expect(limiter.tryAcquire(2), isTrue);
    });

    test('limit aşımında kalan bekleme süresini bildirir', () {
      var now = DateTime(2026, 1, 1, 12, 0, 0);
      final limiter = TokenBucketRateLimiter(
        capacity: 1,
        refillInterval: const Duration(seconds: 10),
        clock: () => now,
      );

      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.retryAfter(), const Duration(seconds: 10));

      now = now.add(const Duration(seconds: 4));
      expect(limiter.retryAfter(), const Duration(seconds: 10));

      now = now.add(const Duration(seconds: 6));
      expect(limiter.retryAfter(), Duration.zero);
    });

    test('acquire yetersiz jeton olduğunda RateLimitExceededException fırlatır', () {
      final limiter = TokenBucketRateLimiter(
        capacity: 1,
        refillInterval: const Duration(seconds: 10),
      );

      expect(limiter.tryAcquire(), isTrue);
      expect(
        () => limiter.acquire(),
        throwsA(isA<RateLimitExceededException>()),
      );
    });
  });
}
