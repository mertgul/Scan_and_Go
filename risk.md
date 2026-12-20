# Scan & Go — Kalan Güvenlik Açıkları ve Eksikler Raporu

**Son Denetim:** 7 Aralık 2026  
**Durum:** Önceki raporda yer alan ve tamamen çözülen maddeler (Firestore kuralları, sabit demo admin şifreleri ve hızlı giriş butonları, `_isDemoAdmin`, ESL `httpbin.org` isteği, iOS `Info.plist` izinleri, Google Maps hardcoded anahtarı, kök `main.dart.js`, V1 XOR salt, sabit fallback turnike anahtarları, `KRİTİK-02`, `YÜKSEK-02`, `YÜKSEK-04`, `YÜKSEK-06`, `ORTA-01`, yerel fiş önbelleğinin `SecureStorageService`'e taşınması, `.gitignore` Firebase istemci yapılandırma kuralları ve production `mock_` UID kısıtlaması) bu belgeden temizlenmiştir. Aşağıda **yalnızca hâlâ eksik veya kısmen açık kalan** maddeler listelenmektedir.

---

## 🚨 1. Kritik Seviye Kalan Açıklar (Critical Severity)

### [KRİTİK-05] Cüzdan Bakiye Yüklemesinin Gerçek Ödeme Sağlayıcısına Bağlı Olmaması
* **İlgili Dosyalar:**
  - [`functions/index.js:966-1004`](file:///c:/Users/mertg/Desktop/scan_and_go/scan_and_go/functions/index.js#L966-L1004) (`topUpWallet`)
  - [`lib/providers/auth_provider.dart:375-424`](file:///c:/Users/mertg/Desktop/scan_and_go/scan_and_go/lib/providers/auth_provider.dart#L375-L424) (`addBalance`, `updateBalance`, `spendBalance`)
* **Mevcut Durum & Eksik:**
  `firestore.rules` müşterinin doğrudan `balance` yazmasını engellese, `dev` dışı ortamlarda `ServerCheckoutService.topUpWallet` kullanılsa ve `mock_` UID kabulü yalnızca emülatör (`FUNCTIONS_EMULATOR === 'true' && ALLOW_MOCK_AUTH === 'true'`) ile sınırlandırılmış olsa da:
  1. `topUpWallet` Cloud Function'ı gerçek bir ödeme sağlayıcısı (Iyzico/Stripe/3D Secure) onayı veya ödeme işlem kimliği (transaction/webhook) doğrulamadan doğrudan tutarı bakiyeye eklemektedir.
  2. `AuthProvider.updateBalance` ve `spendBalance` ile `dev` ortamı `addBalance` yolu istemci kodunda hâlâ mevcuttur.

---

### [KRİTİK-06] Gerçek Bir Ödeme PSP Doğrulaması Olmaması (Simüle Ödeme Akışı)
* **İlgili Dosyalar:**
  - [`lib/screens/payment_screen.dart:69-95`](file:///c:/Users/mertg/Desktop/scan_and_go/scan_and_go/lib/screens/payment_screen.dart#L69-L95)
  - [`lib/screens/payment/widgets/three_d_secure_dialog.dart:45-98`](file:///c:/Users/mertg/Desktop/scan_and_go/scan_and_go/lib/screens/payment/widgets/three_d_secure_dialog.dart#L45-L98)
* **Mevcut Durum & Eksik:**
  Ödeme ekranında 3D Secure modalı (`ThreeDSecureDialog`) eklenmiş olsa da banka API'sine bağlı değildir; herhangi bir 6 haneli kod veya sabit `849201` sandbox kodu girildiğinde `Future.delayed` sonrasında ödeme onaylanmaktadır. Iyzico, Stripe veya Adyen gibi gerçek bir PSP SDK + sunucu webhook doğrulaması henüz yoktur.

---

## 🛠️ 2. Kalan Düzeltme Adımları (Özet Yol Haritası)

1. **Gerçek Ödeme & Bakiye Doğrulaması Entegre Edin:**
   - `PaymentScreen` ve `topUpWallet` fonksiyonlarını gerçek bir PSP (Iyzico / Stripe / Adyen) + sunucu webhook doğrulamasına bağlayın; sabit `849201` 3DS sandbox kodunu production'da devre dışı bırakın.
   - `AuthProvider.updateBalance` / `spendBalance` gibi istemci bakiye mutasyonlarını kaldırıp tüm bakiye işlemlerini sunucuya taşıyın.
2. **İzlenen Firebase Yapılandırma Dosyalarını Git Takibinden Çıkarın (İsteğe Bağlı Repo Temizliği):**
   - `.gitignore` kuralları eklenmiştir; daha önce commit edilmiş `android/app/google-services.json` dosyasını lokal dosyayı silmeden takipten çıkarmak için `git rm --cached android/app/google-services.json` çalıştırılabilir.
