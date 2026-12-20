# 📋 Scan & Go — Kalan Geliştirme Görevleri (v4.0)

> **Güncelleme:** 2026-11-02
> **Durum:** Faz 1, Faz 2 ve Faz 3 tamamlandı. Aşağıdaki maddeler henüz uygulanmamış veya kısmen eksik olan gerçek görevlerdir.

---

## ✅ TAMAMLANAN BAŞLICA ÖZELLİKLER (Referans)

| Özellik | Dosya |
|:---|:---|
| Firestore whitelist güvenlik kuralları (`balance`, `loyaltyPoints` koruması) | `firestore.rules:81-88` |
| `/system/api_keys` sadece staff/admin erişimi | `firestore.rules:129-131` |
| Gate token dinamik HMAC anahtarı (`SystemConfigService`) | `gate_security_token_service.dart:42` |
| Sunucu taraflı QR yenileme (`ServerCheckoutService.renewGateToken`) | `server_checkout_service.dart` |
| 3D Secure 2.0 OTP Dialog | `three_d_secure_dialog.dart` |
| Radial Countdown Pulse + `withValues` | `dynamic_exit_card.dart` |
| Personel Denetim Ekranı (`BasketAuditScreen`) | `basket_audit_screen.dart` |
| BLE IoT Terazi Servisi (`SmartScaleService`) | `smart_scale_service.dart` |
| BLE Beacon Servisi (`BleBeaconService`) | `ble_beacon_service.dart` |
| GIB E-Arsiv Fatura PDF (`ReceiptPdfBuilder`) | `receipt_pdf_builder.dart` |
| APM / Telemetri (`TelemetryService`) | `telemetry_service.dart` |
| Iade ve Uyusmazlik Akisi (`RefundDisputeSection`) | `refund_dispute_section.dart` |
| `shared_carts` üyelik tabanlı güncelleme kuralı | `firestore.rules:102-114` |
| `consumed_gate_tokens` yalnızca Admin SDK yazabilir | `firestore.rules:112-117` |

---

## 🔴 KALAN KRİTİK GÖREVLER

### K-3. ⚠️ Gerçek Ödeme PSP Entegrasyonu
- **Mevcut Durum**: `payment_screen.dart` içindeki kredi kartı akışı `Future.delayed` ile simüle edilmekte.
  `ThreeDSecureDialog` gerçek bir banka API'sine bağlı değil; `849201` sandbox kodu production'da da çalışır.
- **Yapılacak**:
  - Iyzico, Stripe veya Adyen Flutter SDK entegrasyonu.
  - Gerçek banka OTP kanalından doğrulama ve sandbox kodunun production'da disable edilmesi.
  - PCI-DSS SAQ-A tokenizasyon.

### K-4. ⚠️ Apple Pay & Google Pay (`pay` paketi)
- **Yapılacak**: Flutter `pay` paketi ile biyometrik onaylı tek dokunuşlu ödeme.

---

## 🟡 ORTA ÖNCELİKLİ EKSİKLER

### O-1. Çevrimdışı Yüksek Hızlı Yerel Veritabanı
- **Mevcut Durum**: `SharedPreferences` kullanılıyor; 10.000+ SKU'da UI donması yaratır.
- **Yapılacak**: `Isar`, `Hive` veya `Drift (SQLite)` + B-Tree indeks + SQLite FTS5 fuzzy arama.

### O-2. Kamera Güç Tasarrufu (Auto-Sleep & ROI)
- **Mevcut Durum**: `scanner_screen.dart` kamera 60 FPS sürekli açık kalıyor.
- **Yapılacak**:
  - 45 saniye hareketsizlikte kamera `pause()`, ivmeölçer hareketinde uyandırma.
  - `MobileScanner`'da `scanWindow` ROI ile CPU kullanımını ~%60 azaltma.

### O-3. GitHub Actions CI/CD Pipeline
- **Yapılacak**: `.github/workflows/ci.yml`:
  - Her PR'da `flutter analyze` + `flutter test`.
  - `main` merge'de Android AAB build + Firebase Hosting deploy.

### O-4. Uçtan Uca Entegrasyon Testleri
- **Mevcut Durum**: Birim testleri var, `integration_test` paketi ile e2e test yok.
- **Yapılacak**: `integration_test` ile Barkod Tara → Sepete Ekle → Ödeme → Turnike QR tam akışı.

---

## 🟢 DÜŞÜK ÖNCELİKLİ / GELECEK FAZ

### G-1. React Admin Web Portalı Modernizasyonu
- Anlık sepet canlı radar kartı, CSV/Excel dışa aktarım.
- Glassmorphism koyu mod + tablet/off-canvas responsive drawer.

### G-2. Gerçek Computer Vision (Barkodsuz Ürün Tanıma)
- `object_detection_service.dart` simülasyonu yerine Google ML Kit veya TensorFlow Lite.

### G-3. Gemini API LLM Alışveriş Asistanı
- Sesli tarif önerisinden otomatik sepete ekleme.

### G-4. Kampanya Motoru İyileştirmesi
- "3 Al 2 Öde", çapraz promosyon, kişiselleştirilmiş AI sepet önerileri.

### G-5. Mükerrer Kupon Koruması
- Sunucu tarafında `used_coupons` koleksiyonu ile tekrar kullanım engeli.

---

> 💡 **Not:** K-1 ve K-2 numaralı Firestore güvenlik kuralları kritik öncelikli olup production ortamına geçmeden önce mutlaka uygulanmalıdır.

