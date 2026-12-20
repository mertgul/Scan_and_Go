/// Görsel adreslerini güvenli ve tutarlı biçime getiren yardımcılar.
///
/// Ürün görselleri yönetim panelinden serbest metin olarak girilebildiği için
/// adresler `http://`, `//host/...`, `www.host/...` veya tamamen protokolsüz
/// gelebilir. Android'de cleartext (HTTP) trafiği engellendiğinden bu adresler
/// cihazda hiç yüklenmez. Bu yardımcı, adresi `https://` üzerinden çalışacak
/// şekilde normalize eder.
library;

/// Ağ üzerinden yüklenecek görsel adresini normalize eder.
///
/// Boş veya geçersiz adreslerde boş string döner. `data:` ve `assets/`
/// biçimindeki yerel kaynaklara dokunmaz.
String normalizeImageUrl(String? raw) {
  final value = (raw ?? '').trim();
  if (value.isEmpty) return '';

  // Yerel varlıklar ve gömülü (base64) görseller olduğu gibi bırakılır.
  if (value.startsWith('data:') || value.startsWith('assets/') || value.startsWith('asset:')) {
    return value;
  }

  var url = value;
  if (url.startsWith('//')) {
    url = 'https:$url';
  } else if (url.toLowerCase().startsWith('http://')) {
    // Android network security config cleartext trafiği reddeder.
    url = 'https://${url.substring('http://'.length)}';
  } else if (!url.toLowerCase().startsWith('https://')) {
    // Protokolsüz adres (örn. "images.site.com/a.jpg" veya "www.site.com/a.jpg")
    url = 'https://$url';
  }

  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return '';
  if (uri.scheme != 'http' && uri.scheme != 'https') return '';

  return url;
}

/// Adresin ağ üzerinden yüklenebilir bir görsel olup olmadığını belirtir.
bool isNetworkImageUrl(String? raw) {
  final normalized = normalizeImageUrl(raw);
  if (normalized.isEmpty) return false;
  return normalized.startsWith('http://') || normalized.startsWith('https://');
}
