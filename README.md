# 📱 Scan & Go — Akıllı Perakende ve Mağaza İçi Alışveriş Ekosistemi

![Flutter](https://img.shields.io/badge/Flutter-3.12%2B-blue?logo=flutter)
![Firebase](https://img.shields.io/badge/Firebase-Firestore%20%7C%20Auth-amber?logo=firebase)
![Clean Architecture](https://img.shields.io/badge/Architecture-Clean%20Architecture-emerald)
![Security](https://img.shields.io/badge/Security-HMAC--SHA256%20%7C%20Replay--Proof-teal)
![License](https://img.shields.io/badge/License-MIT-lightgrey)

**Scan & Go**, fiziksel perakende mağaza alışveriş deneyimini uçtan uca dijitalleştiren; müşterilerin ürün barkodlarını kendi akıllı telefonlarıyla okutarak sepet oluşturabildiği, mağaza içi AR yönlendirmesi alabildiği, kasada sıra beklemeden saniyeler içinde ödeme yapıp güvenli turnike QR koduyla çıkış yapabildiği yeni nesil bir mobil ve web ekosistemidir.

Proje, hem müşteriler için **Flutter Mobil Uygulaması**'nı hem de mağaza yöneticileri için modern **React Web Yönetim Portalı (`admin_web`)**'nı içerir.

---

## ✨ Temel Yetenekler ve Özellikler

### 🛡️ 1. Kayıp Önleme ve Turnike Güvenliği (Loss Prevention)
* **Kriptografik Turnike Çıkış QR Kodu:** Fiş oluşturulduğunda HMAC-SHA256 imzalı, 2 dakikalık zaman aşımına (TTL) ve tek kullanımlık `nonce` değerine sahip dinamik çıkış token'ı üretilir.
* **Kalıcı Replay-Attack Koruması:** Tüketilen geçiş token'ları Firestore veritabanına işlenir; cihaz yeniden başlatılsa veya farklı turnikelerde okutulsa dahi aynı QR kodun tekrar kullanımı engellenir.
* **Rastgele Sepet Denetimi (Random Basket Audit):** Alışveriş hızı, sepet tutarı ve müşteri geçmişini analiz eden dinamik risk skoru algoritması şüpheli durumlarda görevli denetimi tetikler.
* **Görevli Denetim Arayüzü:** Mağaza personeli müşterinin QR kodunu okutarak sepet içerisinden rastgele seçilen ürünleri kamera ile tarayarak fiziksel sepet doğrulaması yapar.
* **18+ Yaş Sınırı ve Güvenlik Alarmlı Ürünler:** Tütün/alkol veya güvenlik etiketli ürünler sepete eklendiğinde interaktif onay penceresi açılır ve çıkışta görevli kontrolü zorunlu kılınır.

### 🛒 2. Akıllı Barkod Tarama ve Terazi Entegrasyonu
* **Seri Barkod Okuyucu (Batch Scanning):** Kamerayı ürünlere tutarak aralıksız birden fazla barkodu peş peşe algılayan, mükerrer okuma korumalı (cooldown) ve inceleme panelli tarama motoru.
* **GS1 / EAN-13 Terazi ve Şarküteri Çözümleyici:** Market terazilerinden basılan `20-29` önekli değişken gramajlı ve fiyat gömülü etiketleri anında kg fiyatı ve gramaja dönüştüren ayrıştırıcı.
* **Global Ürün Veritabanı (Open Food Facts):** Bilinmeyen ürün barkodları tek tıkla küresel veri tabanından sorgulanarak görsel, kategori ve marka bilgileriyle sisteme kaydedilir.

### 👥 3. Sosyal ve Birlikte Alışveriş (Shared Cart & Split Bill)
* **Ortak Sepet Modu:** Arkadaş veya aile grupları 6 haneli davet koduyla aynı sepete bağlanabilir, herkes kendi telefonundan ürün ekleyip çıkarabilir.
* **Canlı Hesap Bölüşümü (Split Bill):** Eşit bölüşüm (`equal`), tek kişinin ödemesi (`single`) veya herkesin kendi eklediği ürünü ödemesi (`itemized`) seçenekleriyle anlık pay hesaplama.

### 💳 4. Ödeme, Cüzdan ve Dijital Fiş
* **Esnek Ödeme Yöntemleri:** Kredi kartı, Mağaza Cüzdanı (`Wallet`) ve Sadakat Puanları (`Loyalty Points`) ile karma ödeme.
* **Biyometrik Ödeme Onayı:** Cüzdan ödemelerinde FaceID veya Parmak İzi ile güvenli doğrulama.
* **Tırtıklı Dijital Fiş ve PDF Fatura:** Gerçek kağıt fiş görünümünde dijital fiş tasarımı ve tek tıkla resmi, kurumsal A4 formatında Türkçe karakter uyumlu PDF fatura indirme/yazdırma.
* **Self-Servis İade & İtiraz:** Müşteriler geçmiş fişlerindeki ürünler için adet belirterek iade talebi oluşturabilir; onaylandığında tutar otomatik cüzdana aktarılır.

### 🗺️ 5. AR Navigasyon ve Mağaza İçi Rota Optimizasyonu
* **A\* ve TSP (Gezgin Satıcı) Rota Çizimi:** Sepetteki ürünlerin mağaza reyonlarındaki koordinatları hesaplanarak en kısa yürüyüş rotası 2D haritada çizilir.
* **Artırılmış Gerçeklik (AR Navigation):** Canlı kamera görüntüsü üzerinde fütüristik yönlendirme okları, mesafe göstergeleri ve hedef ürün bulucu HUD ekranı.

### 📍 6. Çoklu Şube ve Geofencing Bildirimleri
* **GPS Tabanlı Şube Tespiti:** Kullanıcının konumuna göre en yakın şubenin otomatik seçilmesi ve harita üzerinde 50m geofence çemberlerinin gösterimi.
* **FCM & Yerel Bildirimler:** Müşteri market kapsama alanına girdiğinde hoş geldiniz bildirimi ve şube indirimleri gönderimi.

### 🗣️ 7. Sesli Alışveriş Asistanı
* **Eller Serbest Alışveriş:** Doğal konuşma diliyle Türkçe ve İngilizce komutları işleyen ("sepete süt ekle", "ekmeği çıkar", "sepet tutarım ne kadar?") sesli asistan motoru.

### 📊 8. Çift Platformlu Yönetici Paneli (Mobile & React Web)
* **Canlı KPI Dashboard:** Toplam ciro, kâr, sepet ortalaması ve `FL Chart` ile interaktif kategori satış grafikleri.
* **Kritik Stok Alarmları:** 5 adetten az kalan ürünler için kırmızı alarm listesi ve stok çakışma çözümleyicisi (`Conflict Resolution`).
* **ESL (Elektronik Raf Etiketi) Entegrasyonu:** Fiyat veya indirim güncellendiğinde dijital raf etiketlerini anında senkronize eden altyapı.

---

## 🏗️ Proje Mimarisi (Clean Architecture)

Proje, sürdürülebilirlik ve test edilebilirlik için **Clean Architecture** prensiplerine göre yapılandırılmıştır:

```
lib/
├── core/                  # Çekirdek yardımcılar
│   ├── errors/            # Özel Exception ve Hata sınıfları
│   └── logging/           # Merkezi telemetri ve hata yakalayıcı (TelemetryService)
├── data/                  # Veri katmanı
│   └── datasources/local/ # O(1) RAM indeksli yüksek performanslı önbellek (LocalStorageEngine)
├── domain/                # İş mantığı (Use Cases & Repository arayüzleri)
├── models/                # Varlık modelleri (Product, Store, Receipt, Coupon, vb.)
├── providers/             # State Management (Cart, Auth, Theme, Localization, SharedCart)
├── services/              # Dış servisler ve entegrasyonlar
│   ├── checkout_security_validator.dart   # İstemci sepet ve fiyat tahrifatı doğrulayıcısı
│   ├── gate_security_token_service.dart   # Turnike HMAC-SHA256 QR token servisi
│   ├── weighing_barcode_parser.dart       # GS1 / EAN-13 terazi barkodu çözümleyici
│   ├── database_service.dart              # Firestore & Storage veritabanı köprüsü
│   └── notification_service.dart          # FCM & Local Notifications
├── utils/                 # A* Pathfinder, string benzerlik ve resim yardımcıları
├── widgets/               # Ortak atomik UI bileşenleri
└── screens/               # Kullanıcı arayüz ekranları
    ├── home/              # Mağaza vitrini, reyonlar ve ürün detayları
    ├── scanner/           # Kamera, lazer animasyonu ve çoklu okuma paneli
    ├── cart/              # Sepet yönetimi, kuponlar ve ortak alışveriş
    ├── payment/           # Kredi kartı ve biyometrik cüzdan ödeme ekranı
    ├── receipt/           # Dijital fiş, QR çıkış kodu ve iade başlatma
    ├── ar/                # Artırılmış gerçeklik rota kılavuzu
    └── admin/             # Mobil personel ve yönetici gösterge paneli

admin_web/                 # React (Vite) Tabanlı Mağaza Yönetim Web Portalı
├── src/
│   ├── components/        # Dashboard, Ürünler, Kuponlar, Kullanıcılar, İadeler, Şubeler
│   ├── firebase.js        # Web Firebase SDK yapılandırması
│   └── App.jsx            # Yönetici portalı ana navigasyon ve durum yönetimi
```

---

## 🔒 Güvenlik Mimarisi

* **Rol Tabanlı Erişim:** Firestore güvenlik kuralları (`firestore.rules`) seviyesinde yetki yükseltme (Privilege Escalation) tamamen engellenmiştir.
* **Stok Güvenliği:** Sıradan müşterilerin katalog fiyatlarını değiştirmesi yasaklanmış; sadece ödeme sırasında atomik stok düşümüne izin verilmiştir.
* **Denetim İzi Koruması:** Fişlerin müşteriler tarafından veritabanından silinmesi engellenmiş, geriye dönük mali ve güvenlik denetim izi garantiye alınmıştır.
* **Gelişmiş Fiyat Doğrulaması:** Yetkisiz/tanımsız ürün barkodları ve 1 kuruş gibi tahrif edilmiş terazi barkodları güvenlik motoru tarafından anında reddedilir.

---

## 🚀 Başlangıç ve Kurulum

### Ön Koşullar
* Flutter SDK (v3.12.0 veya üzeri)
* Dart SDK (v3.0.0 veya üzeri)
* Node.js & npm (React Web Admin Paneli için - opsiyonel)
* Etkin bir Firebase Projesi (`Firestore`, `Authentication`, `Messaging`)

### 1. Flutter Mobil Uygulamasını Çalıştırma

1. Projeyi klonlayın:
   ```bash
   git clone https://github.com/mertgul/scan-go.git
   cd scan-go
   ```

2. Bağımlılıkları yükleyin:
   ```bash
   flutter pub get
   ```

3. Uygulamayı başlatın:
   ```bash
   flutter run
   ```

### 2. React Admin Web Portalını Çalıştırma (`admin_web`)

1. Web dizinine geçin:
   ```bash
   cd admin_web
   ```

2. Bağımlılıkları yükleyip dev sunucusunu başlatın:
   ```bash
   npm install
   npm run dev
   ```

---

## 🧪 Testlerin Çalıştırılması

Projede güvenlik doğrulayıcıları, turnike token algoritmaları, terazi barkod çözümleyicileri ve mimari katmanları kapsayan otomatik testler yer alır:

```bash
# Tüm birim, güvenlik ve widget testlerini çalıştır
flutter test

# Spesifik güvenlik testlerini çalıştır
flutter test test/checkout_security_test.dart
flutter test test/gate_security_token_test.dart
flutter test test/weighing_barcode_test.dart
```

---

## 🛠️ Kullanılan Teknolojiler

| Alan | Kullanılan Kütüphane ve Teknolojiler |
| :--- | :--- |
| **Mobil Çerçeve** | Flutter (Material 3) & Dart |
| **Yönetim Paneli** | React 18, Vite, Lucide Icons, CSS Grid/Flex |
| **Durum Yönetimi** | Provider |
| **Veritabanı & Kimlik** | Firebase Core, Cloud Firestore, Firebase Auth |
| **Kamera & Barkod** | Mobile Scanner, QR Flutter, Crypto (HMAC-SHA256) |
| **Konum & Harita** | Geolocator, Google Maps Flutter |
| **Erişilebilirlik & Ses** | Speech to Text, Flutter TTS |
| **Grafikler & PDF** | FL Chart, PDF, Printing |
| **Tipografi** | Google Fonts (Outfit, Share Tech Mono) |

---

## 📄 Lisans

Bu proje [MIT Lisansı](LICENSE) kapsamında lisanslanmıştır.
