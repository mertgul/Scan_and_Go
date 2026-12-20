# Scan & Go Yol Haritası (Roadmap)

Bu doküman, **Scan & Go Market** projesinin ticari ve gerçek bir market ortamında (Production) kullanılabilmesi için yapılması planlanan orta ve uzun vadeli hedefleri ile şimdiye kadar tamamlanmış olan hedefleri listeler.

---

## 🛠️ Bekleyen Hedefler & Yol Haritası (Gelecek Özellikler)

### 📌 Terazi Barkodu Çözümleyici (GS1 / EAN-13 Weighing Barcode Parser) (Orta Vadeli)
- **Açıklama**: Marketlerdeki manav, kasap veya fırın terazilerinin çıkardığı özel tartılı barkodların (genellikle 27 veya 29 ile başlar) çözümlenmesi.
- **Çözüm**: Kamera bu barkodu okuduğunda, sistem bunun tartılı ürün olduğunu anlamalı, ağırlığı ayrıştırmalı (örn. 750 gram) ve birim fiyatla çarparak sepete otomatik eklemelidir.

### 📌 Resmi E-Fatura / E-Arşiv Fatura Entegrasyonu (Orta Vadeli)
- **Açıklama**: Alışveriş sonunda oluşturulan PDF fişinin, GİB (Gelir İdaresi Başkanlığı) standartlarına uygun resmi e-Arşiv veya e-Fatura belgesine dönüştürülmesi.
- **Çözüm**: Bir e-fatura entegratör API'si (örn. Paraşüt, EDM, Uyumsoft) kullanılarak ödeme sonrası faturanın otomatik kesilmesi ve kullanıcının e-posta adresine gönderilmesi.

### 📌 AI Destekli Akıllı Fiş Analizi & Masraf Yönetimi (AI Receipt Analyzer & Expense Manager) (Orta Vadeli)
- **Açıklama**: Müşterilerin geçmiş alışveriş fişlerini ve tüketim alışkanlıklarını analiz ederek kişiselleştirilmiş bütçe takibi ve tasarruf önerileri sunulması.
- **Çözüm**: Kullanıcının sepet verileri ve harcama sıklıkları üzerinden yerel veya bulut AI modelleriyle masraf kategorizasyonu yapılması ve akıllı tasarruf bildirimleri gönderilmesi.

### 📌 Dinamik Fiyatlandırma ve Yapay Zeka Tabanlı Talep Tahmini (Dinamik Fiyatlandırma) (Orta Vadeli)
- **Açıklama**: Admin paneli için marketteki ürünlerin fiyatlarının talep yoğunluğu, stok seviyesi ve son kullanma tarihine (SKT) göre otomatik optimize edilmesi.
- **Çözüm**: Firestore'daki ürünlerin SKT verileri yaklaştıkça fiyat düşüşü yapan ve admin panelinde dinamik fiyat güncellemelerini yöneten yapay zeka algoritması.

### 📌 Akıllı Raf Stok Uyarı Sistemi (Smart Shelf Restocking Alert) (Orta Vadeli)
- **Açıklama**: Müşteri sepete bir ürün eklemek istediğinde rafta fiziksel ürün kalmadığını veya etiketin hatalı olduğunu fark ederse tek butonla personele bildirim gönderebilmesi.
- **Çözüm**: Scanner ekranına "Rafta Bulunamadı/Hatalı Etiket" butonu eklenmesi; basıldığında admin/staff panelindeki görevlilere reyon bilgisiyle birlikte canlı iş emri uyarısı düşmesi.

### 📌 Gerçek Ödeme Ağ Geçidi Entegrasyonu (Uzun Vadeli)
- **Mevcut Durum**: Ödeme ekranı sahte kart bilgileriyle simüle ediliyor.
- **Çözüm**: Stripe veya iyzico entegrasyonu ile 3D Secure destekli gerçek kartlı ödeme altyapısının kurulması.

### 📌 Self-Checkout Güvenlik Terazisi & Bluetooth Entegrasyonu (Uzun Vadeli)
- **Açıklama**: Müşterilerin alışverişi bitirdikten sonra fiziki bir tartım istasyonuna (Security Scale) giderek sepetlerindeki toplam ağırlığı doğrulaması.
- **Çözüm**: Sepetin teorik ağırlığı ile Bluetooth veya IoT API aracılığıyla teraziden okunan fiziksel ağırlığı karşılaştıran ekran.

### 📌 Konum Bazlı Anlık Bildirimler (Push & Geotargeting) (Uzun Vadeli)
- **Açıklama**: Müşteri şubenin yakınından geçtiğinde cep telefonuna özel teklif bildirimleri gelmesi.
- **Çözüm**: FCM (Firebase Cloud Messaging) ve arka plan lokasyon izleme (background location tracking) entegrasyonu.

### 📌 AI Destekli Alışveriş Listesi ve Tahminleyici (Uzun Vadeli)
- **Açıklama**: Geçmiş sipariş sıklıklarına göre eksilen ürünleri (örn. Süt, yumurta) tahmin edip alışverişe başlamadan önce hatırlatma.
- **Çözüm**: Yerel makine öğrenmesi modelleri veya bulut AI servisleri ile entegre tahminleme.

### 📌 NFC ile Temassız Hızlı Geçiş ve Ödeme (NFC Fast Pass) (Uzun Vadeli)
- **Açıklama**: Mağaza çıkış kapısında QR kod gösterme yerine, telefonun NFC çipi kullanılarak temassız geçiş sağlanması.
- **Çözüm**: Çıkış kapılarındaki NFC donanımlarıyla entegrasyon; ödemesi yapılmış fiş token'ının NFC protokolüyle kapı turnikesine aktarılarak anında doğrulama ve geçiş yapılması.

### 📌 Akıllı Alışveriş Sepeti Donanım Entegrasyonu (Smart Cart IoT Sync) (Uzun Vadeli)
- **Açıklama**: Uygulamanın, mağazalardaki ekranlı ve IoT sensörlü fiziki akıllı sepet donanımlarıyla senkronize edilmesi.
- **Çözüm**: BLE (Bluetooth Low Energy) teknolojisiyle fiziki sepet donanımına bağlanma; telefondan eklenen ürünün sepet ekranında ve tartı sensörlerinde eş zamanlı olarak senkronize edilmesi.

### 📌 Akıllı Alışveriş Arabası Kilidi (NFC Smart Cart Unlock) (Uzun Vadeli)
- **Açıklama**: Fiziki market arabalarının, XML/NFC veya QR kodu okutularak otomatik olarak kilidinin açılması ve alışverişe başlanabilmesi.
- **Çözüm**: IoT arabası kilitleri ile mobil uygulamanın entegrasyonu.

### 📌 IoT Destekli Akıllı Çıkış Turnikesi Entegrasyonu (Uzun Vadeli)
- **Açıklama**: Çıkış kapısı QR kod doğrulaması başarılı olduğunda fiziki çıkış turnikesinin otomatik olarak açılması.
- **Çözüm**: MQTT veya WebSocket protokolü üzerinden turnike üzerindeki IoT rölesine sinyal gönderilmesi.

---

## 🎉 Tamamlanan Hedefler & Özellikler

### ✅ Kişiselleştirilmiş AR Kampanyaları ve Oyunlaştırma (AR Gamification & Ads)
- **Açıklama**: AR navigasyon ekranı açıkken mağaza içinde gezen müşterilere, önünden geçtikleri reyonlarda 3D hediye kutuları veya indirim görsel efektleri sunulması ve yapay zeka destekli dinamik engel kaçınma (bypass) rotalama.
- **Çözüm**: `ArPerspectivePainter` ile süzülen 3D altın hazine kutusu çizimi, 2. adımda tetiklenen kupon kazanım popup'ı, 4. adımda koridor ortasında beliren AI engel engellemesi, sesli/görsel HUD uyarıları ve "Rotayı Yeniden Hesapla" bypass metodu entegre edildi. (Ağustos 2026'da uygulandı)

### ✅ Bilgisayarlı Görü ile Barkodsuz Ürün Tanıma (Computer Vision Object Detection)
- **Açıklama**: Manav veya fırın reyonundaki barkodsuz veya etiketsiz ürünlerin (örn. elma, domates, simit) kamera üzerinden yapay zeka ile otomatik tanınması. (Ağustos 2026'da uygulandı)

### ✅ Yapay Zeka Destekli Kişiselleştirilmiş Akıllı Kampanyalar (AI Personalized Campaigns)
- **Açıklama**: Kullanıcının sepetindeki ürün kompozisyonuna göre sepetle ilişkili dinamik kampanya kuponları anlık olarak üretilip sunulması. (Ağustos 2026'da uygulandı)

### ✅ Çoklu Dil ve Küresel Para Birimi Desteği (Multi-Currency & Localization)
- **Açıklama**: Almanca (`de`), İspanyolca (`es`), İngilizce (`en`) ve Türkçe (`tr`) dil seçenekleri ile canlı döviz paritesi üzerinden USD ($), EUR (€), GBP (£) ve TRY (₺) para birimi desteği. (Ağustos 2026'da uygulandı)

### ✅ Müşteri Sadakat Puanları (Sadakat Programı)
- **Açıklama**: Alışverişlerden puan kazanılması ve puanların sonraki alışverişlerde indirim olarak kullanılabilmesi. (Ağustos 2026'da uygulandı)

### ✅ Paylaşımlı Sepet ve Grup Alışverişi (Shared Cart & Split Bill)
- **Açıklama**: Arkadaş veya aile gruplarının aynı mağazada ortak bir sepetle alışveriş yapması ve hesabı bölüşmesi. (Ağustos 2026'da uygulandı)

### ✅ Biyometrik Onaylı Güvenli Cüzdan Ödemesi (Secure Wallet Biometrics)
- **Açıklama**: Cüzdan ödemelerinde yetkisiz işlemleri engellemek için parmak izi veya FaceID doğrulaması. (Ağustos 2026'da uygulandı)

### ✅ Çevrimdışı Alışverişlerde Çakışma Yönetimi (Offline Sync Conflict Resolver)
- **Açıklama**: Yerel cache'ten satılan ürünlerin ağ geri geldiğinde stok kontrolü ve çakışma çözümü. (Ağustos 2026'da uygulandı)

### ✅ Çoklu Barkod Tarama (Batch Scanning)
- **Açıklama**: Çoklu barkodları peş peşe hızlıca algılayıp sepete toplu ekleme. (Ağustos 2026'da uygulandı)

### ✅ Sesli Alışveriş Asistanı ve Erişilebilirlik Desteği (Voice Assistant & Accessibility)
- **Açıklama**: Sesli komutlarla sepet yönetimi ve erişilebilirlik desteği. (Ağustos 2026'da uygulandı)

### ✅ Artırılmış Gerçeklik (AR) ile Mağaza İçi Ürün Bulucu ve Rota Kılavuzu (AR Navigation & Route Finder)
- **Açıklama**: 3D oklar ve görsel konum işaretçileri ile mağaza içi rota kılavuzluğu. (Ağustos 2026'da uygulandı)

### ✅ Kapsamlı Güvenlik, Sır (Secret) Yönetimi ve İşlem Bütünlüğü
- **Açıklama**: İade tutar doğrulamaları, staff yetki kısıtlamaları, XOR SHA-256 tuzlaması ve .env.local gizlilik yapılandırmaları. (Ağustos 2026'da uygulandı)
