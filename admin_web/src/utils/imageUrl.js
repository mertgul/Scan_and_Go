/**
 * Ürün görsel adreslerini güvenli ve tutarlı biçime getiren yardımcılar.
 *
 * Görsel adresi panelden serbest metin olarak girilebildiği için `http://`,
 * `//host/...`, `www.host/...` veya tamamen protokolsüz gelebilir. Mobil
 * uygulama Android'de cleartext (HTTP) trafiğini engellediği için bu adresler
 * cihazda hiç yüklenmez. Adres burada `https://` üzerinden çalışacak şekilde
 * normalize edilir ve Firestore'a normalize edilmiş hali yazılır.
 */

/** Ağ üzerinden yüklenecek görsel adresini normalize eder. */
export function normalizeImageUrl(raw) {
  const value = String(raw ?? '').trim();
  if (!value) return '';

  // Gömülü (base64) görseller olduğu gibi bırakılır.
  if (value.startsWith('data:') || value.startsWith('assets/') || value.startsWith('asset:')) {
    return value;
  }

  let url = value;
  if (url.startsWith('//')) {
    url = `https:${url}`;
  } else if (url.toLowerCase().startsWith('http://')) {
    // Mobil uygulama cleartext trafiği reddeder.
    url = `https://${url.slice('http://'.length)}`;
  } else if (!url.toLowerCase().startsWith('https://')) {
    // Protokolsüz adres (örn. "images.site.com/a.jpg" veya "www.site.com/a.jpg")
    url = `https://${url}`;
  }

  try {
    const parsed = new URL(url);
    if (!parsed.hostname) return '';
    if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') return '';
    return url;
  } catch {
    return '';
  }
}

/** Adresin ağ üzerinden yüklenebilir bir görsel olup olmadığını belirtir. */
export function isNetworkImageUrl(raw) {
  const normalized = normalizeImageUrl(raw);
  return normalized.startsWith('http://') || normalized.startsWith('https://');
}
