# Scan & Go - Tamamlanan Özellikler (Features)

Bu doküman, **Scan & Go Market** projesinde şimdiye kadar başarıyla geliştirilmiş ve entegre edilmiş tüm özellikleri teknik detaylarıyla listeler.

---

## 🛡️ Güvenlik & Doğrulama (Loss Prevention)

1. **Rastgele Sepet Denetimi (Random Basket Audit)**:
   - Ödeme yapıldığında risk skoru (ilk alışveriş, yüksek sepet tutarı, anormal alışveriş hızı) hesaplayan arka plan algoritması.
   - Risk puan limitine göre güvenlik denetim zarı tetiklenmesi.
   - Görevli ekranında fişten rastgele 3 ürün seçilmesi, bu ürünlerin manuel onaylanması veya mobil kamerayla ürün barkodu okutularak fiziksel olarak doğrulanması.

2. **Çıkış Kapısı QR Doğrulama Sistemi (Exit Gate Validator)**:
   - Fiş detayında gösterilen çıkış QR kodunun statik metinden dinamik, zaman damgalı (2 dakika geçerli) ve checksum imzalı bir güvenlik token'ına dönüştürülmesi.
   - Zaman aşımı kontrolü, imza doğrulaması ve denetim durumu takibi.
   - Süre dolduğunda müşterinin tek tıkla QR kodunu güncelleyebilmesini sağlayan dinamik yenileme butonu.

3. **Yaş Sınırı ve Güvenlik Etiketli Ürünler (Security Tags)**:
   - Alkol ve tütün ürünleri için yaş doğrulaması (18+) uyarısı, değerli/alarm etiketli ürünler için alarm sökümü gereksinimleri.
   - Mobil ve Web admin panellerinde ürün eklerken/düzenlerken "Yaş Sınırı Kontrolü" ve "Güvenlik Alarmı var" seçenekleri.
   - Müşteri uygulamada kısıtlı bir ürünü sepete eklediğinde (taradığında) kamerayı otomatik durduran, çıkışta görevli kontrolü olacağını bildiren ve onay isteyen interaktif popup dialog uyarısı.
   - Kısıtlı ürün içeren tüm alışverişlerde sepet denetiminin (audit) otomatik olarak zorunlu kılınması.

---

## 🛒 Operasyonel Altyapı & Müşteri İlişkileri

4. **Self-Servis İade ve Fiş Hata Bildirimi (Self-Service Dispute & Refund)**:
   - Kullanıcıların geçmiş fişlerinden hatalı çekilen veya iade edilmek istenen ürünler için talep oluşturabilmesi.
   - Daha önceki iadeler göz önüne alınarak kalan iade edilebilir miktarın dinamik kontrolü.
   - Mobil Admin ve React Web Admin panellerinden taleplerin onaylanıp/reddedilmesi.
   - Onaylandığı anda Firestore transaction'ları ile canlı cüzdan bakiyesi iadesi.

5. **Resmi PDF Fiş / Fatura Belgesi Üretimi & İndirme**:
   - Fiş detay sayfasında `pdf` ve `printing` kütüphaneleri kullanılarak Türkçe karakter temizlemeli, kurumsal A4 fatura tasarımlı resmi PDF belgesi üretilmesi.
   - Mobil cihazlarda tek tıkla işletim sisteminin yerel yazdırma ve PDF kaydetme/indirme veya paylaşma penceresinin açılması.

---

## 🗺️ Reyon Haritası & ESL Dijital Raf Etiketleri

6. **Mağaza İçi 2D Harita Rota Optimizasyonu**:
   - Sepetteki ürünlerin koordinatlarını A* ve TSP (Gezgin Satıcı - Nearest Neighbor) algoritmalarıyla sıraya dizen ve CustomPainter ile optimize rota çizimi.
   - Web admin panelinde haritanın fareyle sürüklenerek çizilmesini ve Firestore'a kaydedilmesini sağlayan **Dinamik Grid Editör**.

7. **Artırılmış Gerçeklik (AR) ile Mağaza İçi Ürün Bulucu ve Rota Kılavuzu (AR Navigation)**:
   - Sepetteki veya aranılan ürünlerin mağaza içi konumlarına ulaşmak için kameradan canlı fütüristik AR kılavuz çizgisi ve yönlendirme okları.
   - Görsel işaretçiler (Visual Anchors - QR Kodlar) ile konum ve yön kalibrasyonu.
   - 2D optimize edilmiş rotayı 3D perspektifle çizerek fütüristik HUD ekranı üzerinde yön gösterimi.

8. **ESL (Electronic Shelf Label - Elektronik Raf Etiketi) Entegrasyonu**:
   - Mobil ve web admin panellerinde fiyat veya indirim güncellendiği anda gerçek zamanlı ESL Webhook (`https://httpbin.org/post`) tetiklenerek dijital etiket fiyat güncelleme simülasyonu.

---

## 📍 Çoklu Şube & Geofencing

9. **Çoklu Mağaza (Multi-Store) ve GPS Geofencing**:
   - GPS konumuna göre şube tespiti.
   - Google Haritalar üzerinde şubelerin ve 50m'lik geofence alanlarının gösterimi.
   - Şube bazlı dinamik stok ve fiyatlandırma veritabanı yönetimi.
   - Satış sonrası stok düşümlerinin şube bazlı Firestore transaction'ları ile yapılması.

---

## 🛍️ Sepet, Kampanya & AI Öneriler

10. **Akıllı Sepet Öneri Motoru (Recommendation Engine)**:
    - Sepete eklenen ürünleri analiz ederek çapraz satış önerileri sunan carousel (kahve yanına filtre kağıdı/süt, atıştırmalık yanına içecek vb.).

11. **Hedef Odaklı Kampanyalar**:
    - Sepet tutarı hedeflerini izleyen ilerleme çubukları ve 150 TL'de %20 indirim, 200 TL'de ücretsiz hediye çikolata kazanımı ve otomatik hediye ekleme.

12. **Dinamik İndirim Kuponu Yönetimi**:
    - Admin panelinden kupon kodu ekleme/silme ve sepette dinamik kupon uygulama.

13. **Stok / Envanter Takip Sistemi**:
    - Satış sonrası stok düşümü, stok limiti kontrolü ve Admin Dashboard üzerinde kritik envanter limit uyarıları.

14. **Çoklu Barkod Tarama (Batch Scanning)**:
    - Müşterinin tek tek tarama yapmak yerine kamerayı ürünlere doğru tutarak peş peşe birden fazla ürünü hızlıca algılayıp sepete toplu ekleyebilmesi.
    - Mükerrer okumayı önleyen Cooldown filtresi ve geçici taranan listeyi düzenleme imkanı sunan Batch Review Panel arayüzü.

---

## 📶 Çevrimdışı (Offline) Mod Desteği

15. **Çevrimdışı Alışveriş Desteği**:
    - İnternet yokken yerel cache (Persistence) üzerinden barkod tarama ve sepet doldurma.
    - Bağlantı durumunu takip eden banner uyarısı ve internet geri geldiğinde otomatik stok eşitleme.

16. **Çevrimdışı Alışverişlerde Çakışma Yönetimi (Offline Sync Conflict Resolver)**:
    - İnternet yokken çevrimdışı yapılan satışta stok tükendiyse bağlantı geldiğinde oluşan stok çakışmalarının yönetimi.
    - Stok sıfırın altına düşerse Mobil Admin panelinde otomatik "Stok Çakışması/Düzeltme Talebi" uyarısı ve admin tarafında bunu çözmeyi sağlayan Conflict Resolution Dialog ekranı.

---

## 📦 Ürün Yönetimi & Küresel Barkod API

17. **Bilinmeyen Barkodlar İçin Global API**:
    - Admin panelinde Open Food Facts API entegrasyonu ile yeni barkod girildiğinde isim, marka, kategori ve görsel bilgilerini küresel veritabanından tek tıkla otomatik forma çekme.

---

## 📊 Yönetim ve İstatistik

18. **Gelişmiş Analitik Grafikler & Dashboard**:
    - Admin Dashboard üzerinde haftalık ciro çizgi grafiği, ödeme yöntemi dağılım çubukları ve güvenlik denetim analiz özet kartları.
    - `fl_chart` kullanılarak kategori bazlı satış cirosu dağılımını gösteren interaktif pasta grafik (Pie Chart) ve dokunulduğunda parlayan interaktif legend göstergeleri.

19. **Bulut Veritabanı (Firestore)**:
    - Ürünler, kuponlar, satış fişleri ve iadelerin yerel hafızadan Firebase Firestore'a taşınarak anlık senkronizasyonu.

20. **Gerçek Üye Kayıt, Giriş & Google Auth**:
    - E-posta/şifre ile kayıt, şifre sıfırlama, Google ile Giriş ve Firestore rol yönetimi.

---

## ♿ Erişilebilirlik & Sesli Komutlar

21. **Sesli Alışveriş Asistanı ve Erişilebilirlik (Voice Assistant & Accessibility)**:
    - Görme engelli veya elleri dolu olan müşterilerin sesli komutlarla sepeti yönetebilmesini ve bilgi alabilmesini sağlayan sesli asistan modülü.
    - Cihazın yerel ses tanıma (STT) ve ses sentezleme (TTS) kütüphaneleri ile entegre edilmiş, Türkçe ve İngilizce "sepete süt ekle", "ekmeği çıkar", "sepetimi listele", "dil değiştir" gibi komutları algılayıp sesli yanıt veren sistem.
