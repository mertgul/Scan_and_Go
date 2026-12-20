# 📋 Sonrası — Yayın (Production) Öncesi Sizin Yapmanız Gereken Adımlar

Kod ve yapılandırma dosyalarındaki teknik hazırlıklar (`build.gradle.kts` signing/ProGuard yapısı, `proguard-rules.pro`, `.gitignore` kuralları, `SecureHttpClient` HTTPS/release zorunluluğu, `firestore.rules`, `functions/index.js` emülatör kısıtı ve şifreli önbellek) tamamlanmıştır.

Aşağıdakiler ise **dış hesaplar, gizli anahtarlar, canlı sunucu sertifikaları veya gerçek cihaz/Xcode ortamı gerektirdiği için** yayın öncesinde sizin adım adım yapmanız gereken işlemlerdir.

---

## Adım 1 — Canlı SSL Pinning SPKI Pinlerini Alıp Aktifleştirin

Şu an [network_security_config.xml](android/app/src/main/res/xml/network_security_config.xml) içindeki `<pin-set>` bloğu yorum satırındadır (yanlış veya eski pin ile canlı trafiğin kesilmemesi için). Canlıya çıkmadan önce kendi sunucunuzdan gerçek pinleri alın:

1. **SPKI SHA-256 Base64 pinlerini çekin** (OpenSSL kurulu bir terminalden):
   ```bash
   # 1) Cloud Functions endpoint'iniz (bölgeniz / proje ID'niz farklıysa URL'yi güncelleyin):
   openssl s_client -servername us-central1-scan-go-3802d.cloudfunctions.net \
     -connect us-central1-scan-go-3802d.cloudfunctions.net:443 </dev/null 2>/dev/null \
     | openssl x509 -pubkey -noout \
     | openssl pkey -pubin -outform der \
     | openssl dgst -sha256 -binary \
     | openssl base64

   # 2) Firestore endpoint'i:
   openssl s_client -servername firestore.googleapis.com \
     -connect firestore.googleapis.com:443 </dev/null 2>/dev/null \
     | openssl x509 -pubkey -noout \
     | openssl pkey -pubin -outform der \
     | openssl dgst -sha256 -binary \
     | openssl base64
   ```
   > **Önemli:** Android `<pin-set>` için her zaman **en az 2 pin** girin (1 aktif yaprak/ara sertifika + 1 yedek Root CA / Backup pin, örn. Google Trust Services `GTS Root R1` / `GTS Root R4`). Tek pin girerseniz Google sertifika yenilediğinde tüm kullanıcıların bağlantısı kesilir!

2. **Dart ve Android XML dosyalarını güncelleyin:**
   - [lib/core/utils/secure_http_client.dart](lib/core/utils/secure_http_client.dart) içindeki `_pinnedSha256Thumbprints` listesine yeni pinlerinizi yazın.
   - [android/app/src/main/res/xml/network_security_config.xml](android/app/src/main/res/xml/network_security_config.xml) dosyasında `<pin-set expiration="YYYY-MM-DD">` bloğunun `<!-- ... -->` yorumunu kaldırın, yeni pinleri yazın ve `expiration` tarihini bugünden en az 6-12 ay sonrasına (sertifika/uygulama güncelleme döngünüze göre) ayarlayın.

3. **Sertifika Yenileme Takvimi Oluşturun:**
   - Takviminize 6 ayda bir hatırlatıcı ekleyin.
   - Yeni sertifika pinini **eski pini silmeden** ekleyin, yeni uygulama sürümünü yayınlayın, kullanıcıların büyük kısmı güncelledikten sonra eski pini kaldırın.

---

## Adım 2 — Android Release Keystore Oluşturun

[android/app/build.gradle.kts](android/app/build.gradle.kts) dosyası `android/key.properties` dosyasını (veya CI'da `KEYSTORE_PATH`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD` ortam değişkenlerini) otomatik okuyacak şekilde ayarlanmıştır.

1. **Keystore dosyasını oluşturun** (proje kökünden PowerShell / Terminal ile):
   ```powershell
   mkdir android/keystore
   keytool -genkey -v -keystore android/keystore/release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias scanandgo_release
   ```
   - Oluştururken belirlediğiniz **store password** ve **key password** değerlerini parola yöneticinize yedekleyin (kaybederseniz Google Play'de uygulamanızı bir daha güncelleyemezsiniz).

2. **`android/key.properties` dosyasını oluşturun** (bu dosya `.gitignore` içindedir, asla Git'e eklenmez):
   ```properties
   storePassword=BURAYA_KEYSTORE_SIFRENIZI_YAZIN
   keyPassword=BURAYA_KEY_SIFRENIZI_YAZIN
   keyAlias=scanandgo_release
   storeFile=keystore/release.jks
   ```

3. **Release imzasının SHA-1 / SHA-256 parmak izini alın** (Adım 3'te Firebase ve Maps kısıtlaması için gerekecek):
   ```powershell
   keytool -list -v -keystore android/keystore/release.jks -alias scanandgo_release
   ```

---

## Adım 3 — Firebase & Google Maps Production Ayarları

1. **Android `google-services.json` kontrolü ve Git temizliği:**
   - `android/app/google-services.json` dosyasının canlı (production) Firebase projenize ait olduğundan emin olun.
   - Firebase Console → Project Settings → Android App bölümüne Adım 2.3'te aldığınız **release SHA-1 ve SHA-256** parmak izlerini ekleyin (Firebase Auth ve Google Sign-In için zorunludur), ardından güncel `google-services.json` dosyasını yeniden indirip yerine koyun.
   - `.gitignore` güncellenmiştir; daha önce Git geçmişine eklenmiş olan dosyayı lokal dosyayı silmeden takipten çıkarmak için şunu çalıştırın:
     ```bash
     git rm --cached android/app/google-services.json
     ```

2. **iOS `GoogleService-Info.plist` ekleme:**
   - Şu an projede `ios/Runner/GoogleService-Info.plist` bulunmamaktadır.
   - Firebase Console → Project Settings → iOS App ekleyin (Bundle ID olarak Xcode'daki değer, örn. `com.scanandgo.scanAndGo`), `GoogleService-Info.plist` dosyasını indirip `ios/Runner/GoogleService-Info.plist` konumuna koyun (`.gitignore` tarafından korunmaktadır).

3. **Google Maps API Anahtarını Kısıtlama:**
   - [android/local.properties](android/local.properties) içinde `MAPS_API_KEY` zaten tanımlıdır.
   - Google Cloud Console → **APIs & Services → Credentials** ekranında bu API anahtarını düzenleyin:
     - **Application restrictions:** `Android apps` seçip paket adını (`com.scanandgo.scan_and_go`) ve release keystore SHA-1 parmak izini ekleyin (iOS kullanılacaksa iOS Bundle ID için ayrı kısıtlı anahtar oluşturun).
     - **API restrictions:** Yalnızca kullandığınız API'lerle (ör. Maps SDK for Android / iOS, Places API) sınırlandırın.

---

## Adım 4 — iOS Production İmzalama (macOS + Xcode)

1. `ios/Runner.xcworkspace` dosyasını Xcode'da açın.
2. **Runner → Signing & Capabilities** sekmesinde:
   - Apple Developer hesabınızı (Team) seçin.
   - **Bundle Identifier** değerini Firebase ve App Store Connect kaydınızla eşleştirin (şu an `com.scanandgo.scanAndGo`).
   - Release konfigürasyonu için Distribution Certificate & Provisioning Profile'ın seçili olduğunu doğrulayın.
3. App Store Connect'te uygulama kaydını oluşturup TestFlight / App Store yüklemesi yapın.

---

## Adım 5 — Firebase Rules & Cloud Functions Canlıya Alma ve Kontrol

1. **Kuralları ve Functions'ı emülatörde test edin:**
   ```bash
   firebase emulators:start
   ```
2. **Canlı Firebase projesine dağıtın:**
   ```bash
   firebase deploy --only firestore:rules,functions
   ```
3. **Production Ortam Değişkenlerini Doğrulayın:**
   - Canlı Firebase Functions ortamında `ALLOW_MOCK_AUTH` veya `FUNCTIONS_EMULATOR` değişkenlerinin kesinlikle tanımlı **olmadığını** kontrol edin (`mock_` UID'ler yalnızca ikisi birden `'true'` iken kabul edilir).
   - Firestore `/system/api_keys` dokümanında `gateMasterSecretKey` alanının tanımlı ve güçlü olduğunu (yoksa ilk `checkoutCart`/`renewGateToken` çağrısında otomatik 256-bit üretilir), admin kullanıcınızın Custom Claims rolünün (`role: 'admin'`) tanımlı olduğunu doğrulayın.

---

## Adım 6 — Production Release Build ve Ağ Güvenlik Testi

1. **Android Production App Bundle (Play Store için) oluşturun:**
   ```bash
   flutter build appbundle -t lib/main_prod.dart --flavor prod --release
   ```
2. **Fiziksel cihazda Production Release modunu test edin:**
   ```bash
   flutter run -t lib/main_prod.dart --flavor prod --release
   ```
   - Giriş, barkod/terazi tarama, ödeme, turnike QR üretimi/yenileme ve geçmiş fişlerin çalıştığını doğrulayın.
   - `Dev` hızlı giriş/test çipleri veya `DEBUG` banner görünmediğini kontrol edin.
3. **Ağ Güvenliği (Proxy / Charles / Wireshark) Kontrolü:**
   - Uygulama çalışırken Charles Proxy veya Wireshark ile trafiği dinleyin; hiçbir isteğin şifresiz HTTP üzerinden gitmediğini ve SSL Pinning aktifken sahte proxy sertifikasının reddedildiğini doğrulayın.

---

## Adım 7 — Canlı Ödeme Sağlayıcı Anahtarlarını Girin (Stripe / iyzico / PayTR / Apple Pay / Google Pay)

Stripe, iyzico, PayTR, Apple Pay ve Google Pay entegrasyonları ve Admin Panel yönetimi kodlanmıştır. Canlı tahsilata geçmeden önce:
1. Admin Web Panel → **Ödeme Sistemleri** sekmesinden kullanmak istediğiniz sağlayıcıları (`Stripe`, `iyzico`, `PayTR`, `Apple Pay`, `Google Pay`) aktif edip `Sandbox` / `Canlı (Live)` modunu seçin.
2. Public anahtarları (`Stripe Publishable Key`, `PayTR Merchant ID`, `Apple Pay Merchant ID`, `Google Pay Merchant ID`) ve gizli anahtarları (`Stripe Secret/Webhook Secret`, `iyzico API/Secret Key`, `PayTR Merchant Key/Salt`) kaydedin (gizli anahtarlar doğrudan sunucu-yalnız `system/payment_secrets` kasasına yazılır).
3. Ödeme Sistemleri sayfasında listelenen **Webhook / Callback URL** adreslerini Stripe, iyzico ve PayTR panellerinize tanımlayın.
4. `AuthProvider.updateBalance` / `spendBalance` yalnızca `dev` ortamında çalışır; production'da bakiye işlemleri sunucu üzerinden yürütülür.
