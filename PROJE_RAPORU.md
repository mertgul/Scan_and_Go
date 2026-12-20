# Scan & Go - Proje Raporu

Bu doküman, **Scan & Go Market** projesinin kapsamını, geliştirme sürecinde karşılaşılan teknik zorlukları, kazanılan bilgi ve deneyimleri ile yararlanılan temel kaynakları detaylı bir şekilde özetler.

---

## 1. Projenin Konusu (Project Subject)

**Scan & Go Market**, fiziksel market alışverişlerini tamamen dijitalleştirerek kasa kuyruklarını ortadan kaldırmayı amaçlayan, **Flutter** (Frontend) ve **Firebase** (Backend) altyapılı yenilikçi bir mobil alışveriş ve mağaza yönetim uygulamasıdır. 

Müşteriler mağaza içerisindeyken kendi cep telefonu kameralarını kullanarak ürün barkodlarını okutur, sepetlerini oluşturur ve kasaya gitmeden uygulama üzerinden (mobil cüzdan veya kart ile) ödemelerini tamamlayarak alışverişi bitirir.

### Ana Fonksiyonlar ve Modüller:
* **Güvenlik & Denetim (Loss Prevention)**: Hırsızlığı ve hatalı okumaları önlemek amacıyla geliştirilen **Rastgele Sepet Denetimi (Random Basket Audit)** algoritması ve zaman damgalı, checksum imzalı dinamik **Çıkış Kapısı QR Doğrulama Sistemi**.
* **Çoklu Şube & Konum Yönetimi (Geofencing)**: Kullanıcının GPS konumuna göre şube tespiti ve şubeye özel dinamik stok ve fiyatlandırma yönetimi.
* **Akıllı Rota & Mağaza Haritası**: Mağaza içi 2D harita üzerinde sepet ürünlerinin yerlerini A* ve TSP (Gezgin Satıcı) algoritmalarıyla sıraya dizen optimize rota çizimi.
* **Artırılmış Gerçeklik (AR Navigation)**: Kamera görüntüsü üzerine yerleştirilen 3D oklar ve yönlendirmeler yardımıyla mağaza içi ürün bulma sistemi (QR Kodlu Görsel İşaretçiler yardımıyla konum kalibrasyonu).
* **Erişilebilirlik (Voice Assistant)**: Görme engelli veya elleri dolu kullanıcılar için yerel ses tanıma (STT) ve ses sentezleme (TTS) ile çalışan sesli sepet kontrol asistanı.
* **ESL (Elektronik Raf Etiketi) Entegrasyonu**: Fiyat güncellemelerinin mağazadaki dijital etiketlere anlık yansımasını simüle eden Webhook entegrasyonu.
* **Çevrimdışı Çalışma (Offline Mode)**: İnternet kesintilerinde yerel veritabanı (Persistence) üzerinden alışverişe devam edebilme ve bağlantı geri geldiğinde akıllı çakışma çözümü (Conflict Resolution).

---

## 2. Karşılaşılan Zorluklar (Challenges Faced)

Geliştirme sürecinde çözülen başlıca karmaşık mühendislik ve mimari zorluklar şunlardır:

### 2.1. Çevrimdışı Stok Çakışmaları ve Senkronizasyon (Offline Sync & Conflict Resolution)
* **Zorluk**: İnternet bağlantısı koptuğunda kullanıcının yerel cache üzerinden alışveriş yapabilmesi sağlandı. Ancak kullanıcı çevrimdışıyken sepete eklediği bir ürünün stoğu o esnada online olan başka bir müşteri tarafından tüketilmişse, internet geri geldiğinde stok eksiye düşme riski doğuyordu.
* **Çözüm**: Firestore transaction altyapısı kullanılarak internet geldiğinde stok durumu kontrol edildi. Stok yetersizliği durumunda, admin paneline otomatik olarak "Stok Çakışması/Düzeltme Talebi" uyarısı düşüren ve adminin kararına göre stok dengelemesi yapan interaktif bir çakışma çözüm paneli geliştirildi.

### 2.2. Kapalı Alanda AR Konumlandırma Hassasiyeti (Indoor AR Navigation)
* **Zorluk**: Kapalı alanlarda GPS sinyalinin yetersiz olması nedeniyle mağaza içi navigasyonda sapmalar yaşanıyordu. Rota çiziminin 3D perspektifle kameraya doğru yansıtılması karmaşık matris hesaplamaları gerektiriyordu.
* **Çözüm**: Mağaza girişine ve belirli reyonlara yerleştirilen QR kodlu görsel işaretçiler (**Visual Anchors**) kullanılarak cihazın konum ve yön kalibrasyonu yapıldı. A* algoritması ile üretilen 2D rotayı, cihazın jiroskopu ve kamerasıyla senkronize ederek 3D uzayda yönlendirici oklar olarak çizdirilmesi sağlandı.

### 2.3. Toplu Barkod Tarama Performansı (Batch Scanning Performance)
* **Zorluk**: Kamerayı ürünlere tuttuğunda ardı ardına aynı barkodun mükerrer okunması sepet verilerini bozuyor; kameranın sürekli aktif olması ise cihazı ısıtıp pil tüketimini artırıyordu.
* **Çözüm**: Taramalar arasına akıllı bir bekleme süresi (cooldown filter) uygulandı. Okunan ürünler doğrudan sepete eklenmeden önce geçici bir liste panelinde (Batch Review Panel) biriktirilerek kullanıcının adet kontrolü yapıp toplu onay vermesi sağlandı.

---

## 3. Öğrenilen Konular (Lessons Learned / Learned Topics)

Projenin hayata geçirilmesi sürecinde kazanılan yetkinlikler ve teorik/pratik disiplinler şunlardır:

* **İleri Seviye Arama ve Yol Bulma Algoritmaları**: Grid tabanlı mağaza koordinatlarında en kısa yolu bulmak için kullanılan **A* (A-Star) algoritması** ile reyonlar arası sıralamayı optimize etmek amacıyla uygulanan **TSP (Travelling Salesperson - Nearest Neighbor)** sezgiseli.
* **Firestore Transaction ve Eşzamanlılık Yönetimi**: Çoklu kullanıcı ortamında yarış durumlarını (Race Conditions) engellemek, para iadeleri ve bakiye yüklemelerinde veri tutarlılığını garanti altına almak için Firestore Transaction yapısının aktif kullanımı.
* **Mobil Donanım Entegrasyonları**: Mobil cihazlarda kamera, GPS/Geolocator modülleri, Jiroskop ve ARCore/ARKit (AR Foundation) kütüphanelerinin donanım seviyesinde yönetimi.
* **Ses Teknolojileri ve Erişilebilirlik**: Cihazların yerel STT (Speech-to-Text) ve TTS (Text-to-Speech) API'leri ile entegre olunarak, arka planda ses komutlarının işlenmesi ve çoklu dil (Türkçe / İngilizce) desteğiyle sesli geri bildirim mimarisinin kurulması.
* **State Management (Provider Pattern)**: Uygulama genelinde sepet durumları, kimlik doğrulama (auth), dil değiştirme (localization), tema durumları ve çevrimdışı bağlantı durumlarının verimli ve performans kaybı yaratmadan yönetimi.

---

## 4. Yararlanılan Kaynaklar (References)

Proje geliştirilirken faydalanılan temel dökümanlar ve servis kaynakları:

1. **Flutter Resmi Dokümantasyonu** ([flutter.dev](https://flutter.dev)): Arayüz bileşenleri, CustomPainter çizim teknikleri ve paket yönetimi rehberleri.
2. **Firebase Firestore & Auth Geliştirici Kılavuzları** ([firebase.google.com/docs](https://firebase.google.com/docs)): Veri modelleme, transactional okuma-yazma işlemleri ve Google Sign-In entegrasyonu.
3. **Open Food Facts API** ([world.openfoodfacts.org](https://world.openfoodfacts.org)): Bilinmeyen global barkodların ürün isimlerini, markalarını ve görsellerini otomatik sorgulamak için kullanılan açık veri tabanı API'si.
4. **AR Foundation & ARCore SDK Dokümantasyonu**: Mobil kamera görüntüleri üzerine 3D ok çizimleri ve görsel çıpa yerleştirme kılavuzları.
5. **A* Search Algorithm and TSP Optimization Literature**: Bilgisayar bilimleri optimizasyon teorileri ve grid haritalama kılavuzları.
6. **Pub.dev Paketleri**:
   * `provider`: State yönetimi için.
   * `fl_chart`: Admin analiz grafikleri için.
   * `speech_to_text` & `flutter_tts`: Sesli asistan altyapısı için.
   * `pdf` & `printing`: Resmi fatura üretimi ve yerel yazdırma için.
   * `geolocator`: GPS tabanlı konum takibi ve Geofencing için.
