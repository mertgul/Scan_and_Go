# 🛡️ Scan & Go — Güvenlik Denetim ve İyileştirme Raporu

**Denetim Tarihi:** 7 Aralık 2026  
**Kapsam:** Mobil Uygulama (`lib/`), Firebase Cloud Functions (`functions/`), React Admin Web Paneli (`admin_web/`), Firestore Kuralları (`firestore.rules`), Android/iOS Ağ Yapılandırması ve Git Takibi.

---

## 1. Özet Durum

| Kategori | Düzeltilen Bulgu | Durum |
|---|---|---|
| Token, Log & Gizli Anahtar İfşası | FCM token logları, Telemetri redaksiyonu, `system/api_keys` secret ayrımı, `SystemConfigService` şifreli önbellek, Web Crypto CSPRNG | ✅ Çözüldü |
| Yetkilendirme & Rol Güvenliği | `firestore.rules` `staff` yetki yükseltme açığı, `inventory` DoS açığı, `Users.jsx` istemci rol yazma fallback'i, `App.jsx` admin sekme kısıtı | ✅ Çözüldü |
| Ödeme, Grup Sepeti & İade | `paySharedCartShare` sunucu fonksiyonu, `spendBalance` sessiz hata yutma açığı, `ThreeDSecureDialog` sandbox butonu, `adminProcessRefund` indirim/adet/mükerrer iade doğrulaması | ✅ Çözüldü |
| Enjeksiyon, Hız Sınırı & Ağ | `csv.js` Formül Enjeksiyonu koruması, Cloud Functions rate limit & store whitelist, Android/Dart SSL Pinning domain ayrımı + yedek Root CA pini | ✅ Çözüldü |
| Yayın Öncesi Sizin Yapacaklarınız | Keystore, iOS `GoogleService-Info.plist`, Firebase API key Console kısıtlaması, canlı `firebase deploy` ve gerçek PSP entegrasyonu | 📋 `sonrası.md` & `risk.md` |

---

## 2. Tespit Edilen ve Düzeltilen Güvenlik Açıkları

### A. Token, Gizli Anahtar ve Release Log Sızıntıları

1. **Release Build Logcat'te Ham FCM Token İfşası**
   - **Dosya:** [`lib/services/notification_service.dart`](lib/services/notification_service.dart)
   - **Sorun:** `debugPrint('Device FCM Token: $_fcmToken')` ve `onTokenRefresh` logları `kDebugMode` koruması olmadan release modunda da cihaz `logcat` çıktısına ham push token ve bildirim içeriği yazıyordu.
   - **Çözüm:** Tüm `debugPrint` çağrıları `if (kDebugMode)` korumasına alındı; FCM token yalnızca debug modda ilk 6 karakteri maskelenerek (`${token.substring(0, 6)}...`) loglanacak şekilde değiştirildi ve `TelemetryService.logAnalytics` içine ham bildirim payload/başlığı yerine yalnızca `hasPayload` boolean bilgisi gönderildi.

2. **Telemetri Log Tamponunda Ham QR Token & Nonce Birikimi**
   - **Dosyalar:** [`lib/core/logging/telemetry_service.dart`](lib/core/logging/telemetry_service.dart), [`lib/services/gate_security_token_service.dart`](lib/services/gate_security_token_service.dart)
   - **Sorun:** Başarısız/başarılı turnike okutmalarında ham `qrData` ve `nonce` değerleri `TelemetryService._logs` içinde tutuluyordu.
   - **Çözüm:** `TelemetryService.log(...)` içine `_sanitizeMetadata` filtresi eklendi (`token`, `secret`, `password`, `qr`, `api_key`, `authorization`, `nonce`, `cvv`, `card`, `pin` ve `SG_GATE_v2|` / `Bearer ` değerleri otomatik `[REDACTED]` ile maskelenir). `GateSecurityTokenService` üzerinden ham `qrData`/`nonce` loglaması kaldırıldı.

3. **`/system/api_keys` Erişimi, Ödeme Secret'ları ve Düz Metin Önbellek**
   - **Dosyalar:** [`firestore.rules`](firestore.rules), [`admin_web/src/components/ApiKeysManager.jsx`](admin_web/src/components/ApiKeysManager.jsx), [`admin_web/src/App.jsx`](admin_web/src/App.jsx), [`lib/services/system_config_service.dart`](lib/services/system_config_service.dart), [`lib/services/gate_security_token_service.dart`](lib/services/gate_security_token_service.dart)
   - **Sorun:**
     - `firestore.rules` üzerinde `system/api_keys` dokümanı `isStaffOrAdmin()` ile tüm `staff` ve `manager` hesaplarına açıktı.
     - `ApiKeysManager.jsx`, sunucu gizli anahtarları (`paymentSecretKey`, `smsGatewayApiKey`) ile `gateMasterSecretKey`'i aynı dokümana yazıyor ve anahtar üretiminde kriptografik olmayan `Math.random()` kullanıyordu.
     - `SystemConfigService`, Maps API anahtarını şifresiz `SharedPreferences`'ta (`cached_maps_api_key`) tutuyordu.
   - **Çözüm:**
     - `firestore.rules` içinde `system/api_keys` okuma/yazma yetkisi **yalnızca `isAdmin()`** ile sınırlandırıldı; `App.jsx` üzerinde `api_keys` sekmesi yalnızca `admin` rolüne gösterildi.
     - `ApiKeysManager.jsx` üzerinden `paymentSecretKey` ve `smsGatewayApiKey` Firestore yazımı kaldırıldı (sunucu secret'ları için `firebase functions:secrets:set` uyarısı eklendi) ve `generateRandomSecret()` Web Crypto CSPRNG (`window.crypto.getRandomValues`) ile 256-bit üretecek şekilde yenilendi.
     - `SystemConfigService` Maps anahtarını `SecureStorageService` (`sag_secure_maps_api_key`) içine taşıyıp eski `SharedPreferences` anahtarını otomatik temizler hale getirildi.
     - `GateSecurityTokenService.verifyGateTokenAsync` güncellenerek personel cihazında `gateMasterSecretKey` bulunmasa bile Production ortamında doğrudan sunucudaki `consumeGateToken` Cloud Function'ına delege edildi (böylece `staff` telefonlarına master HMAC secret indirilmesine gerek kalmadı).

4. **SSL Pinning Uyumsuzluğu ve Geniş Domain Riski**
   - **Dosyalar:** [`android/app/src/main/res/xml/network_security_config.xml`](android/app/src/main/res/xml/network_security_config.xml), [`lib/core/utils/secure_http_client.dart`](lib/core/utils/secure_http_client.dart)
   - **Sorun:** Leaf pinler yalnızca `network_security_config.xml` içindeydi, `secure_http_client.dart` ile senkronize değildi ve `googleapis.com` wildcard alt domainlerinin tamamını yalnızca 2 leaf pine bağlıyordu.
   - **Çözüm:** Android XML'de pin-set yalnızca `us-central1-scan-go-3802d.cloudfunctions.net` ve `firestore.googleapis.com` domainlerine bağlandı; sertifika yenilemesinde kesintiyi önlemek için Google Trust Services `GTS Root R1` (`hxqRlPTu1bMS/0DITB1SSu0vd4u/8l8TjPgfaAp63Xs=`) yedek CA pini eklendi ve `secure_http_client.dart` listesi eşitlendi.

---

### B. Yetkilendirme, Cüzdan, Grup Sepeti ve İade Açıkları

5. **`staff` Rolünün `admin` Yetkisine Yükselme (Privilege Escalation) ve Bakiye Yazma Açığı**
   - **Dosyalar:** [`firestore.rules`](firestore.rules), [`admin_web/src/components/Users.jsx`](admin_web/src/components/Users.jsx)
   - **Sorun:** `users/{userId}` dokümanında `allow update` kuralı `|| isStaffOrAdmin()` izni verdiği için herhangi bir `staff` kullanıcısı Firestore'dan doğrudan kendi rolünü `'admin'` veya bakiyesini yüksek değerlere çekebiliyordu. `Users.jsx` ayrıca `setUserRole` başarısız olduğunda istemciden Firestore'a rol yazıyordu.
   - **Çözüm:** `firestore.rules` içinde `users/{userId}` güncelleme yetkisi `|| isAdmin()` olarak kısıtlandı; `Users.jsx` üzerinde kullanıcı/rol düzenleme yalnızca `admin` rolüne izinli kılındı ve güvensiz fallback kaldırıldı.

6. **Mağaza Envanteri (`inventory`) Müşteri DoS Açığı**
   - **Dosya:** [`firestore.rules`](firestore.rules)
   - **Sorun:** Giriş yapmış her müşteri `stores/{storeId}/inventory/{productId}` belgesinde `stockQuantity` alanını doğrudan düşürebiliyordu (stokları sıfırlama riski).
   - **Çözüm:** Kural `allow create, update, delete: if isStaffOrAdmin();` olarak sıkılaştırıldı (ödeme stok düşümü sunucuda Admin SDK `checkoutCart` ile yapılır).

7. **Ortak Sepet (`SharedCartProvider`) Ödeme & Bakiye Düşmeme Açığı**
   - **Dosyalar:** [`functions/index.js`](functions/index.js) (`paySharedCartShare`), [`lib/services/server_checkout_service.dart`](lib/services/server_checkout_service.dart), [`lib/providers/shared_cart_provider.dart`](lib/providers/shared_cart_provider.dart), [`lib/screens/payment_screen.dart`](lib/screens/payment_screen.dart), [`lib/providers/auth_provider.dart`](lib/providers/auth_provider.dart)
   - **Sorun:**
     - Grup ödemesi sunucu Cloud Function kullanmadan istemcide `shared_carts` güncelliyor ve imzasız QR üretiyordu.
     - `PaymentScreen` cüzdan grup ödemesinde `AuthProvider.spendBalance()` çağırıyor; Firestore `balance` yazımını reddettiğinde `catch (_) {}` hatayı yutup `true` döndürüyordu.
   - **Çözüm:**
     - `functions/index.js` içine atomik `paySharedCartShare` Cloud Function'ı eklendi (üyelik kontrolü, cüzdan bakiye kontrolü ve atomik düşüm, imzalı `SG_GATE_v2` fiş üretimi).
     - `SharedCartProvider.payPersonalShare` öncelikli olarak `ServerCheckoutService.paySharedCartShare` kullanır ve `Production` modda sunucu doğrulaması olmadan fail-closed (`SERVER_CHECKOUT_REQUIRED`) reddeder.
     - `AuthProvider.spendBalance` ve `updateBalance`, `Development` modu dışında (`!AppEnvironment.isDevelopment`) doğrudan istemci bakiye mutasyonunu reddeder (`false` döner).

8. **İade Onayı (`adminProcessRefund`) Hesaplama & Mükerrer İade Doğrulaması**
   - **Dosyalar:** [`functions/index.js`](functions/index.js), [`lib/screens/admin/tabs/refunds_tab.dart`](lib/screens/admin/tabs/refunds_tab.dart), [`admin_web/src/services/adminService.js`](admin_web/src/services/adminService.js)
   - **Çözüm:** Sunucu `adminProcessRefund` içinde fiş sahibi (`receipt.userId === targetUserId`), ürün varlığı, `requestedQty <= purchasedQty`, aynı ürün için daha önce onaylanmış iadelerle toplam satın alınan adedin aşılmaması ve `discountPrice > 0` ise indirimli net fiyat üzerinden hesaplama zorunlu hale getirildi. `adminService.js` ise sunucu iş/yetki redlerinde (`permission-denied`, `failed-precondition`, vb.) yerel fallback'e düşmeyi durdurdu.

9. **3D Secure Sandbox Butonunun Production'da Gizlenmesi**
   - **Dosya:** [`lib/screens/payment/widgets/three_d_secure_dialog.dart`](lib/screens/payment/widgets/three_d_secure_dialog.dart)
   - **Çözüm:** `"Sandbox Koduyla Doğrula (849201)"` butonu `!AppEnvironment.isProduction` koşuluyla yalnızca Dev/Staging ortamlarında görünecek şekilde kısıtlandı. *(Not: Gerçek kart çekimi için `risk.md` içinde yer alan gerçek PSP SDK/webhook entegrasyonu ayrıca gereklidir.)*

10. **CSV Formül Enjeksiyonu & Cloud Functions Rate Limiting / Alan Whitelist'i**
    - **Dosyalar:** [`admin_web/src/utils/csv.js`](admin_web/src/utils/csv.js), [`functions/index.js`](functions/index.js)
    - **Çözüm:** `escapeCell` içinde `=`, `+`, `-`, `@`, `\t`, `\r` ile başlayan değerler `'` ile nötralize edildi; `checkoutCart`, `topUpWallet`, `renewGateToken`, `consumeGateToken`, `paySharedCartShare`, `adminProcessRefund`, `adminUpdateProduct`, `adminSaveStore` ve `setUserRole` üzerine `enforceCallableRateLimit` eklendi; `adminSaveStore` içinde `...storeData` spread yerine alan whitelist'i uygulandı.

---

## 3. Doğrulama & Test Sonuçları

- **`node --check functions/index.js`:** Başarılı (çıkış kodu `0`).
- **`npm --prefix admin_web run lint` (`oxlint`):** `0` hata (`Stores.jsx` ve `Dashboard.jsx` içinde 2 adet önceden mevcut React Hook `exhaustive-deps` uyarısı).
- **`npm --prefix admin_web run build` (`vite build`):** Başarılı (1.44s).
- **`flutter analyze` (değiştirilen 13 Dart/test dosyası):** `No issues found! (ran in 3.7s)`.
- **`flutter test` (tüm proje paketi):** **147 test geçti**, **2 mevcut UI layout testi** başarısız oldu:
  - Geçenler: Tüm güvenlik ve iş mantığı testleri (`checkout_security_test`, `weighing_barcode_test`, `gate_security_token_test`, `flavor_and_mock_isolation_test`, `server_checkout_test`, `system_config_service_test`, `custom_claims_role_security_test`, `shared_cart_lock_test`, `clean_architecture_test`, `smart_scale_and_production_security_test` vb.).
  - Başarısız olan 2 mevcut UI testi: `test/accessibility_and_font_scaling_test.dart` ve `test/widget_test.dart` (`lib/screens/login_screen.dart:119` satırındaki `Row` üzerinde mevcut `RenderFlex overflowed` layout taşması nedeniyle, güvenlik değişikliklerinden bağımsızdır).

---

## 4. Yayın Öncesi Sizin Yapmanız Gereken Kalan Adımlar

Kod dışındaki operasyonel işlemler için [sonrası.md](sonrası.md) ve ödeme altyapısı için [risk.md](risk.md) geçerlidir:
1. **Git / Firebase Key Güvenliği:** `git ls-files` içinde izlenen `android/app/google-services.json` dosyasını `git rm --cached android/app/google-services.json` ile takipten çıkarın; `lib/firebase_options.dart` ve `google-services.json` içindeki Google API anahtarlarını Google Cloud Console'dan paket adınız / Bundle ID / HTTP referrer ile kısıtlayın.
2. **Release Keystore & iOS Signing:** `android/keystore/release.jks` + `android/key.properties` ve `ios/Runner/GoogleService-Info.plist` dosyalarını oluşturup ekleyin (`sonrası.md` Adım 2–4).
3. **Firebase Deploy:** Güncellenen `firestore.rules` ve `functions/index.js` (`paySharedCartShare` dahil) dosyalarını `firebase deploy --only firestore:rules,functions` ile canlıya alın.
4. **Gerçek Ödeme Sağlayıcısı (`risk.md` `[KRİTİK-05]`, `[KRİTİK-06]`):** Gerçek kart tahsilatı ve cüzdan yüklemesi açılmadan önce Iyzico/Stripe/Adyen SDK + sunucu webhook doğrulamasını bağlayın; gizli PSP anahtarlarını yalnızca `firebase functions:secrets:set` üzerinden tanımlayın.
