/**
 * Yönetim paneli için hafif token bucket istek sınırlayıcı.
 *
 * Amaç, OpenFoodFacts gibi ücretsiz dış servislerin dakika başına istek
 * kotasını aşmamak ve 429 yanıtlarında kullanıcıya anlaşılır bir bekleme
 * mesajı göstermektir.
 */

/** Dış servis isteği sınırlandığında fırlatılır. */
export class RateLimitError extends Error {
  constructor(message, retryAfterMs = 0) {
    super(message);
    this.name = 'RateLimitError';
    this.retryAfterMs = retryAfterMs;
  }
}

/** Token bucket tabanlı istek sınırlayıcı. */
export class TokenBucketRateLimiter {
  /**
   * @param {object} options
   * @param {number} options.capacity Ani patlamada izin verilen jeton sayısı.
   * @param {number} options.refillIntervalMs Jeton yenileme aralığı (ms).
   * @param {number} [options.refillTokens] Aralık başına yenilenen jeton.
   * @param {() => number} [options.now] Test edilebilirlik için saat kaynağı.
   */
  constructor({
    capacity,
    refillIntervalMs,
    refillTokens = 1,
    now = () => Date.now(),
  }) {
    if (capacity <= 0 || refillIntervalMs <= 0 || refillTokens <= 0) {
      throw new Error('Geçersiz rate limiter yapılandırması.');
    }

    this.capacity = capacity;
    this.refillIntervalMs = refillIntervalMs;
    this.refillTokens = refillTokens;
    this.now = now;
    this.tokens = capacity;
    this.lastRefill = now();
  }

  /** Kullanılabilir jeton sayısı (kısmi jetonlar dahil). */
  get availableTokens() {
    this.#refill();
    return this.tokens;
  }

  #refill() {
    const current = this.now();
    const elapsed = current - this.lastRefill;
    if (elapsed < this.refillIntervalMs) return;

    const intervals = Math.floor(elapsed / this.refillIntervalMs);
    this.tokens = Math.min(
      this.capacity,
      this.tokens + intervals * this.refillTokens
    );
    this.lastRefill += intervals * this.refillIntervalMs;
  }

  /**
   * Yeni istek için jeton ayırmayı dener.
   * @param {number} [tokens]
   * @returns {boolean}
   */
  tryAcquire(tokens = 1) {
    if (tokens <= 0) return true;
    this.#refill();
    if (this.tokens + 1e-9 < tokens) return false;
    this.tokens -= tokens;
    return true;
  }

  /**
   * İstenen jeton sayısı için tahmini bekleme süresi.
   * @param {number} [tokens]
   * @returns {number} ms
   */
  retryAfterMs(tokens = 1) {
    this.#refill();
    const missing = tokens - this.tokens;
    if (missing <= 0) return 0;
    return Math.ceil(missing / this.refillTokens) * this.refillIntervalMs;
  }
}

/**
 * Uygulama genelindeki dış servis limitleri.
 * OpenFoodFacts: 3 jetonluk patlama, 10 saniyede 1 jeton (dk. ~6 istek).
 */
export const ApiRateLimiters = {
  openFoodFacts: new TokenBucketRateLimiter({
    capacity: 3,
    refillIntervalMs: 10_000,
  }),
};

function parseRetryAfter(headerValue) {
  if (!headerValue) return 30_000;
  const seconds = Number(headerValue);
  if (Number.isFinite(seconds) && seconds > 0) {
    return Math.min(3600, Math.max(1, seconds)) * 1000;
  }
  const date = new Date(headerValue);
  const diff = date.getTime() - Date.now();
  return diff > 0 ? diff : 30_000;
}

/**
 * Sınırlayıcıdan geçen fetch isteği.
 *
 * @param {TokenBucketRateLimiter} limiter
 * @param {string} url
 * @param {RequestInit} [options]
 * @returns {Promise<Response>}
 * @throws {RateLimitError}
 */
export async function rateLimitedFetch(limiter, url, options) {
  if (!limiter.tryAcquire()) {
    const retryAfterMs = limiter.retryAfterMs();
    throw new RateLimitError(
      `Barkod sorgu sınırı aşıldı. Lütfen ${Math.ceil(
        retryAfterMs / 1000
      )} saniye sonra tekrar deneyin.`,
      retryAfterMs
    );
  }

  const response = await fetch(url, options);

  if (response.status === 429) {
    const retryAfterMs = parseRetryAfter(response.headers.get('retry-after'));
    throw new RateLimitError(
      `Dış servis geçici olarak istek kabul etmiyor. Lütfen ${Math.ceil(
        retryAfterMs / 1000
      )} saniye sonra tekrar deneyin.`,
      retryAfterMs
    );
  }

  return response;
}
