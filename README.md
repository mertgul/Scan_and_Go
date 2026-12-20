# 📱 Scan & Go — Akıllı Perakende ve Mağaza İçi Alışveriş Ekosistemi

![Flutter](https://img.shields.io/badge/Flutter-Dart%203.12%2B-blue?logo=flutter)
![React](https://img.shields.io/badge/Admin%20Web-React%2019%20%7C%20Vite%208-61DAFB?logo=react)
![Firebase](https://img.shields.io/badge/Firebase-Firestore%20%7C%20Auth%20%7C%20Functions%20(Node%2020)-amber?logo=firebase)
![Security](https://img.shields.io/badge/Security-HMAC--SHA256%20%7C%20Multi--PSP-teal)

**Scan & Go**, fiziksel perakende mağaza alışveriş deneyimini uçtan uca dijitalleştiren; müşterilerin ürün barkodlarını kendi akıllı telefonlarıyla okutarak sepet oluşturabildiği, mağaza içi AR ve reyon yönlendirmesi alabildiği, kasada sıra beklemeden çoklu ödeme sağlayıcıları (**Stripe, iyzico, PayTR, Apple Pay, Google Pay, Mağaza Cüzdanı**) ile ödeme yapıp kriptografik turnike QR koduyla çıkış yapabildiği mobil + web + serverless ekosistemidir.

Proje üç ana bileşenden oluşur:
- **Flutter Mobil Uygulaması (`lib/`)** — Müşteri alışverişi ve mobil personel/yönetici işlemleri (Dev / Staging / Prod flavor destekli).
- **React Yönetim Portalı (`admin_web/`)** — Mağaza, stok, kullanıcı, iade, işlem, erişim logu ve ödeme sağlayıcısı yönetimi.
- **Firebase Cloud Functions & Firestore Rules (`functions/`, `firestore.rules`)** — Sunucu doğrulamalı ödeme oturumları, webhook işleme, atomik stok düşümü, turnike token imzalama/tüketimi ve denetim kayıtları.

---

## ✨ Temel Yetenekler ve Özellikler

### 🛡️ 1. Kayıp Önleme ve Turnike Güvenliği (Loss Prevention)
* **Sunucu İmzalı Çıkış QR Kodu (`SG_GATE_v2`):** Fiş onaylandığında HMAC-SHA256 imzalı, TTL süreli ve kriptografik `nonce` içeren dinamik çıkış token'ı üretilir (`renewGateToken` desteğiyle).
* **Kalıcı Replay-Attack Koruması:** `consumeGateToken` Cloud Function üzerinden tüketilen QR geçiş token'ları `consumed_gate_tokens` koleksiyonuna yazılır; aynı QR kodun tekrar kullanımı engellenir.
* **Rastgele ve Risk Bazlı Sepet Denetimi:** Sunucu taraflı risk skoru ve `auditStatus` değerlendirmesi ile şüpheli durumlarda görevli denetimi tetiklenir.
* **18+ Yaş Sınırı ve Güvenlik Alarmlı Ürünler:** Kısıtlı veya güvenlik etiketli ürünler sepete eklendiğinde ek onay ve çıkış kontrolü uygulanır.

### 💳 2. Çoklu Ödeme Sağlayıcıları (Multi-PSP) & Cüzdan
* **Desteklenen PSP Altyapıları:** `Stripe` (PaymentIntents + webhook imza/replay kontrolü), `iyzico` (IYZWSv2 HMAC-SHA256), `PayTR` (token + callback HMAC-SHA256), **Apple Pay / Google Pay (`pay` paketi)** ve **Mağaza Cüzdanı**.
* **Sunucu Doğrulamalı Ödeme Oturumları:** `createPaymentSession` -> `verifyAndCompletePayment` -> `paymentWebhook` akışı ile fiyatlar sunucuda katalogdan doğrulanır, tutar eşleşmesi kontrol edilir ve ödeme tamamlanınca atomik stok düşümü yapılır.
* **Admin Panelinden PSP ve Gizli Anahtar Yönetimi:** `PaymentGateways.jsx` üzerinden sağlayıcıların aktiflik, sandbox/live modu ve gizli anahtarları yönetilir; secret değerler istemcinin erişemediği `system/payment_secrets` dokümanında saklanır.
* **Dijital Fiş, PDF Fatura & İade:** Kurumsal A4 PDF fatura oluşturma ve `adminProcessRefund` Cloud Function üzerinden onaylanan self-servis iade akışı.

### 🛒 3. Akıllı Barkod Tarama ve Terazi Entegrasyonu
* **Seri Barkod Okuyucu (Batch Scanning):** Mükerrer okuma korumalı (`cooldown`) ve inceleme panelli seri tarama motoru.
* **GS1 / EAN-13 Terazi Çözümleyici:** Market terazilerinden basılan `20-29` önekli gramaj ve fiyat gömülü barkodların sınır kontrolleriyle ayrıştırılması.
* **Akıllı Terazi & BLE Beacon Altyapısı:** `SmartScaleService` ve `BleBeaconService` servis katmanları.

### 👥 4. Sosyal Alışveriş, Favoriler ve Listeler
* **Ortak Sepet & Hesap Bölüşümü (`SharedCartProvider`):** 6 haneli davet koduyla paylaşımlı sepet; eşit (`equal`), tek kişi (`single`) veya ürün bazlı (`itemized`) ödeme (`paySharedCartShare` ile `payment_sessions` doğrulamalı).
* **Paylaşımlı Alışveriş Listeleri, Kontrol Listesi ve Favoriler:** `SharedListProvider`, `ShoppingChecklistScreen` ve `FavoritesProvider`.

### 🗺️ 5. Mağaza İçi AR Navigasyon, Çoklu Şube ve Sesli Asistan
* **A\* ve TSP Rota Optimizasyonu + AR HUD:** Sepetteki ürünler için en kısa yürüyüş rotası ve kamera tabanlı AR yönlendirme (`ar_navigation_screen.dart`).
* **GPS / Geofencing & Bildirimler:** Aktif şube seçimi, konum tabanlı bildirimler (FCM + local notifications).
* **Sesli Alışveriş Asistanı:** Türkçe/İngilizce doğal sesli komut motoru (`SpeechToText` / `FlutterTts`).

### 📊 6. React Yönetim Portalı (`admin_web/`)
* **Modüller:** `Dashboard`, `Products` (ESL ve CSV içe aktarma), `Stores` (2D mağaza harita editörü), `Transactions`, `Users`, `Refunds`, `Coupons`, `SharedCarts`, `SharedLists`, `AccessLogs`, `ApiKeysManager` ve `PaymentGateways`.
* **Performans & Dayanıklılık:** `React.lazy` + `Suspense` ve `vite.config.js` `manualChunks` ile sekme bazlı kod bölme, kök/sekme `ErrorBoundary` ve `onSnapshot` sorgu limitleri.

---

## 🏗️ Proje Yapısı

```text
scan_and_go/
├── lib/
│   ├── core/                     # Ortam flavor'ları (app_environment), tema, ağ ve SSL yardımcıları
│   ├── data/                     # Yerel önbellek (LocalStorageEngine) ve repository implementasyonları
│   ├── domain/                   # Use case'ler ve repository arayüzleri
│   ├── models/                   # Product, Store, Receipt, Coupon, AR ve liste modelleri
│   ├── providers/                # Auth, Cart, SharedCart, SharedList, Currency, Theme, Voice vb.
│   ├── services/                 # Checkout, PSP, Gate Token, Terazi, AR, BLE, PDF, Config servisleri
│   ├── screens/                  # Home, Categories, Favorites, Scanner, Cart, Payment, Receipt, AR, Admin
│   ├── main_dev.dart             # Dev flavor giriş noktası
│   ├── main_staging.dart         # Staging flavor giriş noktası
│   ├── main_prod.dart            # Production flavor giriş noktası
│   └── firebase_options.example.dart
├── admin_web/                    # React 19 + Vite 8 Yönetim Web Portalı
│   ├── src/
│   │   ├── components/           # Yönetim ekranları ve ortak modallar
│   │   ├── services/             # adminService.js (Cloud Functions & audit log)
│   │   └── utils/                # CSV, görsel URL ve rate limiter yardımcıları
│   └── .env.example
├── functions/                    # Firebase Cloud Functions (Node.js 20)
│   ├── index.js                  # Ödeme oturumları, webhook, fiş, iade, rol ve turnike uçları
│   └── package.json
├── firestore.rules               # Rol bazlı erişim ve collection bazlı yazma kısıtları
├── test/                         # 28 test dosyası (güvenlik, mimari, ödeme, UI/taşma, widget testleri)
├── tool/
│   ├── sims_office/              # Sıfır bağımlılıklı Swarm canlı ofis görselleştiricisi
│   └── ar_scene_preview.dart     # AR sahne önizleme aracı
└── .github/workflows/ci.yml      # GitHub Actions CI iş akışı
```

---

## 🔒 Güvenlik Mimarisi

* **Gizli Anahtar İzolasyonu (`firestore.rules`):** `system/payment_secrets`, `payment_sessions`, `consumed_gate_tokens`, `audit_logs`, `used_coupons` ve `receipts` (create) koleksiyonlarına istemci yazımı kapalıdır (`allow write: if false`). `system/api_keys` yalnızca admin yetkisine açıktır.
* **Custom Claims Rol Kontrolü:** Rol doğrulaması JWT Custom Claims öncelikli yapılır; `users/{uid}` üzerinden istemcinin `role`, `balance` veya `loyaltyPoints` alanlarını yükseltmesi kurallarla engellenir.
* **Ortam Bazlı Mock İzolasyonu:** Canlı (`prod`) flavor ve production Cloud Functions ortamında `mock_` kimlik doğrulaması ve `sandbox_simulation` ödemeleri kapalıdır.
* **Repoda Gizli Bilgi Bulunmaz:** `google-services.json`, `GoogleService-Info.plist`, `lib/firebase_options.dart`, `admin_web/.env.local`, `android/local.properties` ve imza anahtarları `.gitignore` ile korunur; repo içinde yalnızca `.example` şablonları paylaşılır.

---

## 🚀 Başlangıç ve Kurulum

### Ön Koşullar
* Flutter SDK (Dart `3.12.2+`)
* Node.js `20+` ve `npm` (Admin Web & Cloud Functions için)
* Etkin bir Firebase Projesi (`Firestore`, `Authentication`, `Cloud Functions`, `Messaging`)

### 1. Repoyu Klonlayın
```bash
git clone https://github.com/mertgul/Scan_and_Go.git
cd Scan_and_Go
```

### 2. Flutter Mobil Uygulaması Kurulumu
1. Firebase ve Maps şablonlarını kendi proje bilgilerinizle doldurun:
   * `lib/firebase_options.example.dart` -> `lib/firebase_options.dart` (veya `flutterfire configure` çalıştırın)
   * `android/app/google-services.example.json` -> `android/app/google-services.json`
   * `android/local.properties.example` -> `android/local.properties` (içine `MAPS_API_KEY` ve Flutter/SDK yollarını ekleyin)
2. Bağımlılıkları yükleyip çalıştırın:
   ```bash
   flutter pub get
   flutter run -t lib/main_dev.dart --flavor dev
   ```

### 3. React Admin Web Portalı (`admin_web/`)
1. Örnek ortam dosyasını kopyalayıp kendi Firebase Web yapılandırmanızı girin:
   ```bash
   cp admin_web/.env.example admin_web/.env.local
   ```
2. Bağımlılıkları yükleyip geliştirme sunucusunu veya production build'i çalıştırın:
   ```bash
   cd admin_web
   npm install
   npm run lint
   npm run dev
   ```

### 4. Firebase Cloud Functions ve Firestore Kuralları (`functions/`)
```bash
cd functions
npm install
node --check index.js
cd ..
firebase deploy --only firestore:rules,functions
```

> Canlı ortama çıkmadan önce yapılması gereken manuel adımlar (canlı PSP anahtarları, SSL pinning SPKI pinleri, Android release keystore ve API kısıtlamaları) için [sonrası.md](sonrası.md) ve [PRODUCTION_SECURITY_CHECKLIST.md](PRODUCTION_SECURITY_CHECKLIST.md) dosyalarına bakın.

---

## 🧪 Doğrulama ve Testler

```bash
# Flutter statik analiz ve tüm testler (28 test dosyası)
flutter analyze --no-pub
flutter test --no-pub

# Admin Web lint ve production build
npm --prefix admin_web run lint
npm --prefix admin_web run build

# Cloud Functions sözdizimi kontrolü
node --check functions/index.js
```

### Geliştirici Aracı: Sims Office (Swarm İzleyici)
Antigravity Swarm ajanlarının görev ve pano hareketlerini tarayıcıda canlı izlemek için harici paket gerektirmeyen yerel aracı başlatabilirsiniz:
```bash
node tool/sims_office/server.js --open
```

---

## 🛠️ Kullanılan Teknolojiler

| Alan | Kullanılan Kütüphane ve Teknolojiler |
| :--- | :--- |
| **Mobil Çerçeve** | Flutter (Material 3) & Dart `3.12+` |
| **Yönetim Web Paneli** | React `19`, Vite `8`, `oxlint`, Recharts `3`, Lucide React |
| **Backend & Sunucu** | Firebase Cloud Functions (Node.js `20`, `firebase-admin`), Cloud Firestore, Firebase Auth |
| **Ödeme & Güvenlik** | Stripe / iyzico / PayTR HTTP & Webhook entegrasyonları, `pay` (Apple Pay & Google Pay), `local_auth`, `flutter_secure_storage`, HMAC-SHA256 |
| **Durum Yönetimi** | Provider |
| **Kamera, Konum & AR** | Mobile Scanner, QR Flutter, Geolocator, Google Maps Flutter, Vector Math |
| **Ses, Grafik & PDF** | Speech to Text, Flutter TTS, FL Chart, PDF, Printing |
| **Bildirim & Bağlantı** | Firebase Messaging, Flutter Local Notifications, Connectivity Plus |
