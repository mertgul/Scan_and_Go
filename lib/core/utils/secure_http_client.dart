import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import '../config/app_environment.dart';

/// SSL Pinning destekli merkezi guvenli HTTP istemcisi.
///
/// Guvenlik ozellikleri:
/// - Tum baglantilarda HTTPS/TLS zorunlu kilar
/// - SSL Pinning: Sunucu sertifikasinin SHA-256 thumbprint'ini dogrular
///   (Man-in-the-Middle saldirilarina karsi koruma)
/// - Sertifika gecersizse baglantiya izin vermez
///
/// Kullanim:
/// ```dart
/// final client = SecureHttpClient.build();
/// final response = await client.get(Uri.parse('https://...'));
/// client.close();
/// ```
///
/// Daha pratik kullanim icin [SecureHttpClient.post], [SecureHttpClient.get]
/// statik yardimci metodlari kullanilabilir.
class SecureHttpClient {
  SecureHttpClient._();

  // ------------------------------------------------------------------
  // SSL Pinning - Guvenilir sertifika SPKI SHA-256 hash'leri (Base64)
  //
  // Nasil alinir (SPKI SHA-256 Base64):
  //   openssl s_client -servername us-central1-scan-go-3802d.cloudfunctions.net \
  //     -connect us-central1-scan-go-3802d.cloudfunctions.net:443 </dev/null 2>/dev/null \
  //     | openssl x509 -pubkey -noout \
  //     | openssl pkey -pubin -outform der \
  //     | openssl dgst -sha256 -binary \
  //     | openssl base64
  //
  // Her sertifika yenilenmesinde bu liste ve Android network_security_config.xml
  // guncellenmelidir. Uretimde en az iki pin tutun (aktif + yedek).
  // ------------------------------------------------------------------
  static const List<String> _pinnedSha256Thumbprints = [
    // Canlı Firebase Cloud Functions SPKI SHA-256 Base64 pini
    '65UidYOIwd1IGcdSlZs+z8x6JjxOHyAwyaJObXvoLzI=',
    // Canlı Firestore SPKI SHA-256 Base64 pini
    'UdOU07FOcEFWQW0fc2XI1r5TD9xe6G2rEBMFpDWsSYM=',
    // Google Trust Services GTS Root R1 yedek CA pini
    'hxqRlPTu1bMS/0DITB1SSu0vd4u/8l8TjPgfaAp63Xs=',
  ];

  // Production ortaminda veya release modda zorunlu aktif
  static bool _pinningEnabled = !kDebugMode || AppEnvironment.isProduction;

  /// SSL Pinning'i etkinlestirir veya devre disi birakir.
  /// UYARI: Sadece test amaciyla kullanilabiir. Uretimde her zaman true olmalidir.
  @visibleForTesting
  static void setPinningEnabled(bool enabled) {
    _pinningEnabled = enabled;
  }

  /// Pin degerinin yer tutucu (placeholder) veya bos olup olmadigini kontrol eder.
  static bool isPlaceholderPin(String pin) {
    final normalized = pin.trim();
    if (normalized.isEmpty || normalized.length != 44) return true;
    final lower = normalized.toLowerCase();
    return lower.contains('placeholder') ||
        lower.contains('example') ||
        lower.contains('dummy') ||
        lower.contains('changeme') ||
        lower.contains('todo');
  }

  /// Yer tutucu olmayan aktif SHA-256 SPKI/sertifika pinleri.
  static List<String> get activePins =>
      _pinnedSha256Thumbprints.where((p) => !isPlaceholderPin(p)).toList(growable: false);

  /// DER kodlu X.509 sertifikasindan SubjectPublicKeyInfo (SPKI) bolumunu ayiklar.
  static List<int>? _extractSpkiDer(List<int> der) {
    int? readTlvEnd(int start) {
      if (start < 0 || start + 2 > der.length) return null;
      final lenByte = der[start + 1];
      if (lenByte < 0x80) {
        final end = start + 2 + lenByte;
        return end <= der.length ? end : null;
      }
      final numOctets = lenByte & 0x7F;
      if (numOctets == 0 || numOctets > 4 || start + 2 + numOctets > der.length) {
        return null;
      }
      var len = 0;
      for (var i = 0; i < numOctets; i++) {
        len = (len << 8) | der[start + 2 + i];
      }
      final end = start + 2 + numOctets + len;
      return end <= der.length ? end : null;
    }

    int? contentStart(int start) {
      if (start < 0 || start + 2 > der.length) return null;
      final lenByte = der[start + 1];
      if (lenByte < 0x80) return start + 2;
      final numOctets = lenByte & 0x7F;
      if (numOctets == 0 || numOctets > 4 || start + 2 + numOctets > der.length) {
        return null;
      }
      return start + 2 + numOctets;
    }

    if (der.isEmpty || der[0] != 0x30) return null;
    final certContent = contentStart(0);
    if (certContent == null || certContent >= der.length || der[certContent] != 0x30) {
      return null;
    }

    var cursor = contentStart(certContent);
    if (cursor == null) return null;

    // Opsiyonel [0] EXPLICIT version alani
    if (cursor < der.length && der[cursor] == 0xA0) {
      cursor = readTlvEnd(cursor);
      if (cursor == null) return null;
    }

    // serialNumber, signature, issuer, validity, subject alanlarini atla (5 TLV)
    for (var i = 0; i < 5; i++) {
      cursor = readTlvEnd(cursor!);
      if (cursor == null) return null;
    }

    // 6. eleman: SubjectPublicKeyInfo (SEQUENCE)
    if (cursor! >= der.length || der[cursor] != 0x30) return null;
    final spkiEnd = readTlvEnd(cursor);
    if (spkiEnd == null) return null;
    return der.sublist(cursor, spkiEnd);
  }

  /// Verilen DER sertifika baytlarinin tam sertifika veya SPKI SHA-256 Base64
  /// parmak izini tanimli pinlerle dogrular.
  @visibleForTesting
  static bool verifyCertificateDer(
    List<int> derBytes, {
    List<String>? pinsOverride,
  }) {
    final pins = (pinsOverride ?? _pinnedSha256Thumbprints)
        .where((p) => !isPlaceholderPin(p))
        .toList(growable: false);
    if (pins.isEmpty) {
      // Aktif (yer tutucu olmayan) pin yoksa sistem guven zinciriyle devam et
      return true;
    }
    if (derBytes.isEmpty) return false;

    final certHash = base64Encode(sha256.convert(derBytes).bytes);
    if (pins.contains(certHash)) return true;

    final spkiBytes = _extractSpkiDer(derBytes);
    if (spkiBytes != null) {
      final spkiHash = base64Encode(sha256.convert(spkiBytes).bytes);
      if (pins.contains(spkiHash)) return true;
    }
    return false;
  }

  /// SSL Pinning ayarli bir [HttpClient] olusturur.
  ///
  /// Mobil platformlarda (iOS / Android) calisan gercek SPKI/sertifika SHA-256 pinning uygular.
  /// Web platformunda veya debug modunda standart HTTPS kullanilir.
  static HttpClient _buildHttpClient() {
    if (!_pinningEnabled || kIsWeb) {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 10);
      return client;
    }

    final pins = activePins;
    if (pins.isEmpty) {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 10);
      client.badCertificateCallback = (X509Certificate cert, String host, int port) => false;
      return client;
    }

    // Tanimli pinler varsa withTrustedRoots: false ile tum baglantilar
    // sertifika SPKI/DER SHA-256 pin dogrulamasindan gecirilir.
    final context = SecurityContext(withTrustedRoots: false);
    final client = HttpClient(context: context);
    client.connectionTimeout = const Duration(seconds: 10);
    client.badCertificateCallback = (X509Certificate cert, String host, int port) {
      return verifyCertificateDer(cert.der, pinsOverride: pins);
    };
    return client;
  }

  /// Guvenli [http.Client] ornegi olusturur ve doner.
  /// Istemciyi kullandiktan sonra [http.Client.close()] cagrilmalidir.
  static http.Client build() {
    if (kIsWeb) {
      // Web'de IOClient kullanilmaz, standart http.Client yeterlidir
      return http.Client();
    }
    final httpClient = _buildHttpClient();
    return IOClient(httpClient);
  }

  // ------------------------------------------------------------------
  // Statik yardimci metodlar (tek seferlik istekler icin)
  // ------------------------------------------------------------------

  /// Guvenli HTTPS POST istegi atar.
  ///
  /// [url] mutlaka https:// ile baslamalidir, aksi halde [StateError] firlatir.
  static Future<http.Response> post(
    Uri url, {
    Map<String, String>? headers,
    Object? body,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    _assertHttps(url);
    final client = build();
    try {
      return await client.post(url, headers: headers, body: body).timeout(timeout);
    } finally {
      client.close();
    }
  }

  /// Guvenli HTTPS GET istegi atar.
  static Future<http.Response> get(
    Uri url, {
    Map<String, String>? headers,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    _assertHttps(url);
    final client = build();
    try {
      return await client.get(url, headers: headers).timeout(timeout);
    } finally {
      client.close();
    }
  }

  /// Guvenli HTTPS PUT istegi atar.
  static Future<http.Response> put(
    Uri url, {
    Map<String, String>? headers,
    Object? body,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    _assertHttps(url);
    final client = build();
    try {
      return await client.put(url, headers: headers, body: body).timeout(timeout);
    } finally {
      client.close();
    }
  }

  /// Guvenli HTTPS DELETE istegi atar.
  static Future<http.Response> delete(
    Uri url, {
    Map<String, String>? headers,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    _assertHttps(url);
    final client = build();
    try {
      return await client.delete(url, headers: headers).timeout(timeout);
    } finally {
      client.close();
    }
  }

  // ------------------------------------------------------------------
  // Guvenlik Kontrolleri
  // ------------------------------------------------------------------

  /// URL'nin HTTPS kullandigini dogrular. HTTP ise [StateError] firlatir.
  static void _assertHttps(Uri url) {
    final bool enforceStrictHttps = !kDebugMode || AppEnvironment.isProduction;
    if (enforceStrictHttps && url.scheme != 'https') {
      throw StateError(
        '[SecureHttpClient] Guvensiz HTTP baglantisi reddedildi: ${url.toString()}\n'
        'Tum API baglantilari HTTPS kullanmalidir.',
      );
    }
    if (!enforceStrictHttps && url.scheme == 'http') {
      debugPrint(
        '[SecureHttpClient] UYARI: HTTP baglantisi tespit edildi (${url.toString()}). '
        'Uretim ortaminda bu baglanti reddedilecektir.',
      );
    }
  }

  /// Verilen [host] icin pinning'in etkin olup olmadigini kontrol eder.
  static bool isPinningActive() => _pinningEnabled && !kIsWeb;

  /// Pinlenmiş thumbprint listesini doner (salt okunur).
  static List<String> get pinnedThumbprints => List.unmodifiable(_pinnedSha256Thumbprints);
}
