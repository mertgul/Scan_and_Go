# 🔒 Scan & Go — Production Güvenlik Kontrol Listesi (Kalan Maddeler)

> Kod ve yapılandırma tarafında tamamlanan tüm maddeler bu listeden temizlenmiştir. Aşağıda **yalnızca sizin tarafınızdan tamamlanması gereken kalan maddeler** yer almaktadır.
> Adım adım uygulama rehberi için **[sonrası.md](sonrası.md)** dosyasına bakın.

---

## 📋 BÖLÜM 1 — SSL Pinning (Canlı Sertifika Pinleri)

### Adım 1 — Canlı Sertifika SPKI Pinlerini Alın

```bash
# Firebase Cloud Functions endpoint SPKI SHA-256 Base64 pini:
openssl s_client -servername us-central1-scan-go-3802d.cloudfunctions.net \
  -connect us-central1-scan-go-3802d.cloudfunctions.net:443 </dev/null 2>/dev/null \
  | openssl x509 -pubkey -noout \
  | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary \
  | openssl base64

# Firestore endpoint SPKI SHA-256 Base64 pini:
openssl s_client -servername firestore.googleapis.com \
  -connect firestore.googleapis.com:443 </dev/null 2>/dev/null \
  | openssl x509 -pubkey -noout \
  | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary \
  | openssl base64
```

### Adım 2 — Dart ve Android XML Dosyalarına Gerçek Pinleri Girin

- **Dart:** [`lib/core/utils/secure_http_client.dart`](lib/core/utils/secure_http_client.dart) (`_pinnedSha256Thumbprints`)
- **Android XML:** [`android/app/src/main/res/xml/network_security_config.xml`](android/app/src/main/res/xml/network_security_config.xml) (`<pin-set>`)

- [ ] Canlı endpoint SPKI Base64 fingerprint 1 (aktif sertifika) alındı ve güncellendi (`sonrası.md` Adım 1)
- [ ] Yedek (Root/Intermediate CA) fingerprint 2 alındı ve güncellendi (`sonrası.md` Adım 1)
- [ ] `network_security_config.xml` içindeki `<pin-set>` yorumu kaldırıldı ve `expiration` tarihi ayarlandı

---

## 📋 BÖLÜM 2 — Sertifika Yenileme Takvimi

- [ ] Sertifika bitiş tarihini takvime kaydedin (`sonrası.md` Adım 1.3)
- [ ] Bitiş tarihinden **60 gün önce** yeni SPKI pinini alın ve eski pini silmeden ekleyin
- [ ] Yeni sürümü yayınladıktan sonra eski pini kaldırın

---

## 📋 BÖLÜM 3 — Firebase & API Anahtarları

- [ ] `android/app/google-services.json` production Firebase projesine ait olduğu doğrulandı ve `git rm --cached` ile takipten çıkarıldı (`sonrası.md` Adım 3)
- [ ] `ios/Runner/GoogleService-Info.plist` Firebase Console'dan indirilip eklendi (`sonrası.md` Adım 3)
- [ ] Google Cloud Console'da `MAPS_API_KEY` Android paket adı + release SHA-1 ile kısıtlandı (`sonrası.md` Adım 3)

---

## 📋 BÖLÜM 4 — Firebase Güvenlik Kuralları & Functions Dağıtımı

- [ ] Firestore kuralları ve Cloud Functions canlı/emülatör ortamında test edilip deploy edildi (`sonrası.md` Adım 5)

---

## 📋 BÖLÜM 5 — Android Release Keystore

- [ ] Production keystore (`release.jks`) oluşturuldu, şifresi parola yöneticisine kaydedildi ve `android/key.properties` oluşturuldu (`sonrası.md` Adım 2)

---

## 📋 BÖLÜM 6 — iOS Uygulama İmzalama

**Dosya:** `ios/Runner.xcodeproj`

- [ ] Apple Developer Team & Production Signing sertifikası Xcode'da seçildi (`sonrası.md` Adım 4)
- [ ] Bundle ID (`com.scanandgo.scanAndGo` veya hedef production ID) ve Provisioning Profile ayarlandı (`sonrası.md` Adım 4)
- [ ] App Store Connect'te uygulama kaydı oluşturuldu

---

## 📋 BÖLÜM 7 — Son Kontroller & Yayın Öncesi Doğrulama

- [ ] `flutter build appbundle -t lib/main_prod.dart --flavor prod --release` / gerçek cihazda `--release` testi yapıldı (`sonrası.md` Adım 6)
- [ ] Network istekleri Proxy (Charles/Wireshark) üzerinden test edilerek cleartext HTTP olmadığı doğrulandı (`sonrası.md` Adım 6)
