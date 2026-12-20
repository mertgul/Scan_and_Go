import React, { useState, useEffect, useRef, useCallback } from 'react';
import { doc, getDoc, setDoc, serverTimestamp } from 'firebase/firestore';
import { db, auth } from '../firebase';
import { logAdminAction } from '../services/adminService';
import {
  Key,
  Shield,
  Eye,
  EyeOff,
  Copy,
  Check,
  RefreshCw,
  Save,
  Plus,
  Trash2,
  AlertTriangle,
  Lock,
  Sparkles,
  Layers
} from 'lucide-react';

function createRandomGateKey() {
  const bytes = new Uint8Array(32);
  window.crypto.getRandomValues(bytes);
  const hex = Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('').toUpperCase();
  return `SG_KEY_${hex}`;
}

export default function ApiKeysManager({ userRole }) {
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [saveSuccess, setSaveSuccess] = useState(false);
  const [errorMsg, setErrorMsg] = useState('');
  const [copiedField, setCopiedField] = useState(null);

  // Form states (YALNIZCA istemci/turnike yapilandirmasi; sunucu secret'lari Firestore'a kaydedilmez)
  const [googleMapsApiKey, setGoogleMapsApiKey] = useState('');
  const [gateMasterSecretKey, setGateMasterSecretKey] = useState('');
  const [initialGateMasterSecretKey, setInitialGateMasterSecretKey] = useState('');
  const [paymentApiKey, setPaymentApiKey] = useState('');
  const [customKeys, setCustomKeys] = useState([]);
  const copyTimeoutRef = useRef(null);
  const saveTimeoutRef = useRef(null);
  
  // Metadata
  const [lastUpdated, setLastUpdated] = useState(null);
  const [updatedBy, setUpdatedBy] = useState('');

  // Password visibility states
  const [showKey, setShowKey] = useState({
    googleMapsApiKey: false,
    gateMasterSecretKey: false,
    paymentApiKey: false,
  });

  const toggleShow = (fieldName) => {
    setShowKey(prev => ({ ...prev, [fieldName]: !prev[fieldName] }));
  };

  const copyToClipboard = (text, fieldName) => {
    if (!text) return;
    navigator.clipboard.writeText(text);
    setCopiedField(fieldName);
    if (copyTimeoutRef.current) clearTimeout(copyTimeoutRef.current);
    copyTimeoutRef.current = setTimeout(() => setCopiedField(null), 2000);
  };

  // Generate strong random cryptographic secret using Web Crypto CSPRNG (256-bit)
  const generateRandomSecret = () => {
    if (
      gateMasterSecretKey &&
      !window.confirm(
        'Mevcut çıkış turnikesi HMAC master anahtarını değiştirmek, daha önce üretilmiş ve henüz kullanılmamış çıkış fişi tokenlarını geçersiz kılar. Yeni anahtar üretmek istiyor musunuz?'
      )
    ) {
      return;
    }
    setGateMasterSecretKey(createRandomGateKey());
  };

  const fetchApiKeys = useCallback(async () => {
    setLoading(true);
    setErrorMsg('');
    try {
      const docRef = doc(db, 'system', 'api_keys');
      const snap = await getDoc(docRef);
      if (snap.exists()) {
        const data = snap.data();
        setGoogleMapsApiKey(data.googleMapsApiKey || '');
        const loadedMaster = data.gateMasterSecretKey || '';
        setGateMasterSecretKey(loadedMaster);
        setInitialGateMasterSecretKey(loadedMaster);
        setPaymentApiKey(data.paymentApiKey || '');
        setCustomKeys(Array.isArray(data.customKeys) ? data.customKeys : []);
        setUpdatedBy(data.updatedBy || 'Sistem');
        if (data.updatedAt?.toDate) {
          setLastUpdated(data.updatedAt.toDate().toLocaleString('tr-TR'));
        }
      } else {
        // First time initialization: recommend strong defaults
        setGateMasterSecretKey(createRandomGateKey());
      }
    } catch (err) {
      console.error('Error fetching API keys from Firestore:', err);
      setErrorMsg('API anahtarları veritabanından çekilemedi: ' + err.message);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    fetchApiKeys();
    return () => {
      if (copyTimeoutRef.current) clearTimeout(copyTimeoutRef.current);
      if (saveTimeoutRef.current) clearTimeout(saveTimeoutRef.current);
    };
  }, [fetchApiKeys]);

  const handleSave = async (e) => {
    e.preventDefault();
    if (userRole !== 'admin') {
      setErrorMsg('Yalnızca sistem yöneticileri (admin) API anahtarlarını değiştirebilir.');
      return;
    }

    const trimmedMaster = gateMasterSecretKey.trim();
    if (
      initialGateMasterSecretKey &&
      trimmedMaster !== initialGateMasterSecretKey &&
      !window.confirm(
        'Çıkış turnikesi HMAC master anahtarı değiştirildi. Kaydettiğinizde eski fiş QR tokenları geçersiz sayılacaktır. Onaylıyor musunuz?'
      )
    ) {
      return;
    }

    const validCustomKeys = customKeys
      .filter((item) => item.key && item.key.trim().length > 0)
      .map((item) => ({
        id: item.id,
        key: item.key.trim(),
        value: String(item.value ?? ''),
        label: item.label || '',
        isSecret: Boolean(item.isSecret),
      }));

    setSaving(true);
    setErrorMsg('');
    setSaveSuccess(false);

    try {
      const payload = {
        googleMapsApiKey: googleMapsApiKey.trim(),
        gateMasterSecretKey: trimmedMaster,
        paymentApiKey: paymentApiKey.trim(),
        customKeys: validCustomKeys,
        updatedAt: serverTimestamp(),
        updatedBy: auth.currentUser?.email || 'admin',
      };

      const docRef = doc(db, 'system', 'api_keys');
      await setDoc(docRef, payload, { merge: true });
      await logAdminAction({
        action: 'API_KEYS_UPDATED',
        targetId: 'api_keys',
        details: {
          customKeysCount: validCustomKeys.length,
          rotatedGateMasterKey: trimmedMaster !== initialGateMasterSecretKey,
        },
      });

      setInitialGateMasterSecretKey(trimmedMaster);
      setCustomKeys(validCustomKeys);
      setSaveSuccess(true);
      setLastUpdated(new Date().toLocaleString('tr-TR'));
      setUpdatedBy(auth.currentUser?.email || 'admin');
      if (saveTimeoutRef.current) clearTimeout(saveTimeoutRef.current);
      saveTimeoutRef.current = setTimeout(() => setSaveSuccess(false), 4000);
    } catch (err) {
      console.error('Error saving API keys:', err);
      setErrorMsg('Anahtarlar kaydedilemedi: ' + err.message);
    } finally {
      setSaving(false);
    }
  };

  const addCustomKey = () => {
    setCustomKeys(prev => [
      ...prev,
      { id: Date.now().toString(), key: '', value: '', label: '', isSecret: false }
    ]);
  };

  const removeCustomKey = (id) => {
    setCustomKeys(prev => prev.filter(item => item.id !== id));
  };

  const updateCustomKey = (id, field, value) => {
    setCustomKeys(prev => prev.map(item => item.id === id ? { ...item, [field]: value } : item));
  };

  if (loading) {
    return (
      <div className="card card-glass" style={{ padding: '40px', textAlign: 'center' }}>
        <RefreshCw className="animate-spin" size={32} style={{ margin: '0 auto 16px', color: 'var(--primary)' }} />
        <p style={{ color: 'var(--text-secondary)', fontWeight: '600' }}>API ve Güvenlik Anahtarları Yükleniyor...</p>
      </div>
    );
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      {/* Header Card */}
      <div className="card" style={{ padding: '18px 20px' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', flexWrap: 'wrap', gap: '16px' }}>
          <div>
            <div style={{ display: 'flex', alignItems: 'flex-start', gap: '12px', marginBottom: '8px' }}>
              <div style={{
                width: '36px',
                height: '36px',
                borderRadius: 'var(--radius-sm)',
                backgroundColor: 'var(--primary-light)',
                color: 'var(--primary)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                flexShrink: 0
              }}>
                <Key size={18} />
              </div>
              <div>
                <h2 style={{ fontSize: '14px', fontWeight: 600, margin: 0, letterSpacing: '-0.01em' }}>Anahtar Kasası</h2>
                <p style={{ color: 'var(--text-muted)', fontSize: '12.5px', margin: '2px 0 0' }}>
                  Harici servis ve kriptografik anahtarlar koddan bağımsız olarak güvenli veritabanında tutulur.
                </p>
              </div>
            </div>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
            <span className="badge badge-success">
              <Shield size={13} /> Kriptografik Korumalı
            </span>
          </div>
        </div>

        {/* Security Warning Notice */}
        <div className="alert alert-info" style={{ marginTop: '14px' }}>
          <Lock size={16} />
          <div>
            <strong style={{ display: 'block', marginBottom: '2px' }}>Tamamen koddan bağımsız ve güvenli</strong>
            Buraya gireceğiniz hiçbir anahtar GitHub reponuzda veya kaynak kodlarda açıkta yer almaz.
            Mobil uygulama ve servisler anahtarları açılışta Firestore üzerinden doğrudan okur.
            {lastUpdated && (
              <div style={{ marginTop: '6px', fontSize: '11px', opacity: 0.85 }}>
                Son Güncelleme: <strong>{lastUpdated}</strong> — Güncelleyen: <strong>{updatedBy}</strong>
              </div>
            )}
          </div>
        </div>
      </div>

      {/* Notifications */}
      {saveSuccess && (
        <div className="alert alert-success">
          <Check size={16} />
          <span>API anahtarları başarıyla güncellendi ve tüm sistemlere yansıtıldı.</span>
        </div>
      )}

      {errorMsg && (
        <div className="alert alert-danger">
          <AlertTriangle size={16} />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* Form Container */}
      <form onSubmit={handleSave} style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
        
        {/* Section 1: Turnike & Kapı Güvenlik Anahtarı */}
        <div className="card" style={{ padding: '20px' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
            <div>
              <h3 style={{ fontSize: '14px', fontWeight: 600, margin: 0, display: 'flex', alignItems: 'center', gap: '8px' }}>
                <Shield size={18} style={{ color: 'var(--primary)' }} />
                Çıkış Turnikesi HMAC-SHA256 Master Anahtarı
              </h3>
              <p style={{ color: 'var(--text-muted)', fontSize: '12.5px', margin: '2px 0 0 0' }}>
                Market çıkış turnikelerinde ve denetim barkodlarında kullanılan kriptografik imzalama anahtarı.
              </p>
            </div>
            <button
              type="button"
              className="btn btn-secondary"
              onClick={generateRandomSecret}
              style={{ gap: '6px', fontSize: '12px', padding: '8px 14px' }}
            >
              <RefreshCw size={14} /> Yeni Güçlü Anahtar Üret
            </button>
          </div>

          <div className="form-group" style={{ margin: 0 }}>
            <div style={{ display: 'flex', gap: '8px' }}>
              <div style={{ position: 'relative', flex: 1 }}>
                <input
                  type={showKey.gateMasterSecretKey ? 'text' : 'password'}
                  className="form-input"
                  style={{ width: '100%', fontFamily: 'var(--font-mono)', paddingRight: '90px' }}
                  placeholder="Örn: SG_KEY_A9F34..."
                  value={gateMasterSecretKey}
                  onChange={(e) => setGateMasterSecretKey(e.target.value)}
                />
                <button
                  type="button"
                  onClick={() => toggleShow('gateMasterSecretKey')}
                  style={{
                    position: 'absolute',
                    right: '48px',
                    top: '50%',
                    transform: 'translateY(-50%)',
                    background: 'none',
                    border: 'none',
                    cursor: 'pointer',
                    color: 'var(--text-secondary)'
                  }}
                  title={showKey.gateMasterSecretKey ? 'Gizle' : 'Göster'}
                >
                  {showKey.gateMasterSecretKey ? <EyeOff size={18} /> : <Eye size={18} />}
                </button>
                <button
                  type="button"
                  onClick={() => copyToClipboard(gateMasterSecretKey, 'gateMasterSecretKey')}
                  style={{
                    position: 'absolute',
                    right: '14px',
                    top: '50%',
                    transform: 'translateY(-50%)',
                    background: 'none',
                    border: 'none',
                    cursor: 'pointer',
                    color: copiedField === 'gateMasterSecretKey' ? 'var(--success)' : 'var(--text-secondary)'
                  }}
                  title="Kopyala"
                >
                  {copiedField === 'gateMasterSecretKey' ? <Check size={18} /> : <Copy size={18} />}
                </button>
              </div>
            </div>
            <small style={{ display: 'block', marginTop: '6px', color: 'var(--text-muted)' }}>
              Bu anahtarı değiştirdiğinizde daha önce üretilmiş eski fiş tokenları geçersiz sayılır; sistem güvenliğini anında tazeleyebilirsiniz.
            </small>
            <div className="alert alert-warning" style={{ marginTop: '10px', marginBottom: 0 }}>
              <AlertTriangle size={16} />
              <span>
                <strong>Kritik Uyarı:</strong> Bu anahtar turnike doğrulama zincirinde kullanılır; yetkisiz kişilerle paylaşmayın ve yalnızca planlı anahtar rotasyonu sırasında değiştirin.
              </span>
            </div>
          </div>
        </div>

        {/* Section 2: Harita ve Konum Servisleri (Google Maps) */}
        <div className="card" style={{ padding: '20px' }}>
          <div style={{ marginBottom: '16px' }}>
            <h3 style={{ fontSize: '14px', fontWeight: 600, margin: 0, display: 'flex', alignItems: 'center', gap: '8px' }}>
              <Layers size={18} style={{ color: 'var(--secondary)' }} />
              Google Harita & Konum Servisleri (Google Maps API)
            </h3>
            <p style={{ color: 'var(--text-muted)', fontSize: '12.5px', margin: '2px 0 0 0' }}>
              Mobil uygulama mağaza haritası, geofence ve konum bulma fonksiyonlarında kullanılır.
            </p>
          </div>

          <div className="form-group" style={{ margin: 0 }}>
            <label className="form-label">Google Maps API Anahtarı</label>
            <div style={{ position: 'relative' }}>
              <input
                type={showKey.googleMapsApiKey ? 'text' : 'password'}
                className="form-input"
                style={{ width: '100%', fontFamily: 'var(--font-mono)', paddingRight: '90px' }}
                placeholder="AIzaSy..."
                value={googleMapsApiKey}
                onChange={(e) => setGoogleMapsApiKey(e.target.value)}
              />
              <button
                type="button"
                onClick={() => toggleShow('googleMapsApiKey')}
                style={{
                  position: 'absolute',
                  right: '48px',
                  top: '50%',
                  transform: 'translateY(-50%)',
                  background: 'none',
                  border: 'none',
                  cursor: 'pointer',
                  color: 'var(--text-secondary)'
                }}
              >
                {showKey.googleMapsApiKey ? <EyeOff size={18} /> : <Eye size={18} />}
              </button>
              <button
                type="button"
                onClick={() => copyToClipboard(googleMapsApiKey, 'googleMapsApiKey')}
                style={{
                  position: 'absolute',
                  right: '14px',
                  top: '50%',
                  transform: 'translateY(-50%)',
                  background: 'none',
                  border: 'none',
                  cursor: 'pointer',
                  color: copiedField === 'googleMapsApiKey' ? 'var(--success)' : 'var(--text-secondary)'
                }}
              >
                {copiedField === 'googleMapsApiKey' ? <Check size={18} /> : <Copy size={18} />}
              </button>
            </div>
          </div>
        </div>

        {/* Section 3: Ödeme Altyapısı (Yalnızca Public Client Key) */}
        <div className="card" style={{ padding: '20px' }}>
          <div style={{ marginBottom: '16px' }}>
            <h3 style={{ fontSize: '14px', fontWeight: 600, margin: 0, display: 'flex', alignItems: 'center', gap: '8px' }}>
              <Sparkles size={18} style={{ color: 'var(--warning)' }} />
              Ödeme Sağlayıcı Entegrasyonları (PayTR / Stripe / Iyzico)
            </h3>
            <p style={{ color: 'var(--text-muted)', fontSize: '12.5px', margin: '2px 0 0 0' }}>
              Burada yalnızca istemciye açık Public/Publishable anahtar tutulur. Sunucu Secret Key ve SMS Auth Token değerleri güvenlik gereği yalnızca Cloud Functions Secret Manager üzerinden tanımlanmalıdır.
            </p>
          </div>

          <div className="form-group" style={{ margin: 0 }}>
            <label className="form-label">Ödeme API Key (Yalnızca Public / Publishable Anahtar)</label>
            <div style={{ position: 'relative' }}>
              <input
                type={showKey.paymentApiKey ? 'text' : 'password'}
                className="form-input"
                style={{ width: '100%', fontFamily: 'var(--font-mono)', paddingRight: '90px' }}
                placeholder="pk_live_..."
                value={paymentApiKey}
                onChange={(e) => setPaymentApiKey(e.target.value)}
              />
              <button
                type="button"
                onClick={() => toggleShow('paymentApiKey')}
                style={{ position: 'absolute', right: '48px', top: '50%', transform: 'translateY(-50%)', background: 'none', border: 'none', cursor: 'pointer', color: 'var(--text-secondary)' }}
              >
                {showKey.paymentApiKey ? <EyeOff size={18} /> : <Eye size={18} />}
              </button>
              <button
                type="button"
                onClick={() => copyToClipboard(paymentApiKey, 'paymentApiKey')}
                style={{ position: 'absolute', right: '14px', top: '50%', transform: 'translateY(-50%)', background: 'none', border: 'none', cursor: 'pointer', color: copiedField === 'paymentApiKey' ? 'var(--success)' : 'var(--text-secondary)' }}
              >
                {copiedField === 'paymentApiKey' ? <Check size={18} /> : <Copy size={18} />}
              </button>
            </div>
          </div>

          <div className="alert alert-warning" style={{ marginTop: '14px', marginBottom: 0 }}>
            <Lock size={16} />
            <div>
              <strong>Gizli Sunucu Anahtarları (Ödeme Secret / SMS Auth Token):</strong> Güvenlik gereği tarayıcı veya Firestore <code>system/api_keys</code> dokümanına kaydedilmez. Sunucu ortamında <code>firebase functions:secrets:set PAYMENT_SECRET_KEY</code> ile yönetin.
            </div>
          </div>
        </div>

        {/* Section 5: Özel Dinamik Anahtarlar (Custom Key-Value) */}
        <div className="card" style={{ padding: '20px' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
            <div>
              <h3 style={{ fontSize: '14px', fontWeight: 600, margin: 0 }}>
                Özel / Ekstra Sistem Parametreleri & API Anahtarları
              </h3>
              <p style={{ color: 'var(--text-muted)', fontSize: '12.5px', margin: '2px 0 0 0' }}>
                İleride ekleyeceğiniz tüm yeni servisler için kod değiştirmeden anahtar tanımlayabilirsiniz.
              </p>
            </div>
            <button
              type="button"
              className="btn btn-secondary"
              onClick={addCustomKey}
              style={{ gap: '6px', fontSize: '12px', padding: '8px 14px' }}
            >
              <Plus size={14} /> Yeni Parametre Ekle
            </button>
          </div>

          {customKeys.length === 0 ? (
            <div style={{ padding: '20px', textAlign: 'center', color: 'var(--text-muted)', fontSize: '13px', backgroundColor: 'var(--bg-accent)', borderRadius: '12px' }}>
              Henüz özel bir API anahtarı eklenmedi. İhtiyaç halinde "Yeni Parametre Ekle" butonunu kullanabilirsiniz.
            </div>
          ) : (
            <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
              {customKeys.map((item) => (
                <div key={item.id} style={{ display: 'flex', gap: '10px', alignItems: 'center', flexWrap: 'wrap' }}>
                  <input
                    type="text"
                    className="form-input"
                    style={{ flex: '1', minWidth: '160px', fontWeight: '700' }}
                    placeholder="Anahtar Adı (örn: GEMINI_API_KEY)"
                    value={item.key}
                    onChange={(e) => updateCustomKey(item.id, 'key', e.target.value.toUpperCase())}
                  />
                  <input
                    type={item.isSecret ? 'password' : 'text'}
                    className="form-input"
                    style={{ flex: '2', minWidth: '220px', fontFamily: 'var(--font-mono)' }}
                    placeholder="Değer / Parametre"
                    value={item.value}
                    onChange={(e) => updateCustomKey(item.id, 'value', e.target.value)}
                  />
                  <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '12px', cursor: 'pointer', whiteSpace: 'nowrap' }}>
                    <input
                      type="checkbox"
                      checked={Boolean(item.isSecret)}
                      onChange={(e) => updateCustomKey(item.id, 'isSecret', e.target.checked)}
                    />
                    Maskele
                  </label>
                  <button
                    type="button"
                    className="btn btn-danger"
                    onClick={() => removeCustomKey(item.id)}
                    style={{ padding: '10px', borderRadius: '10px' }}
                    title="Sil"
                  >
                    <Trash2 size={16} />
                  </button>
                </div>
              ))}
            </div>
          )}
        </div>

        {/* Action Button Bar */}
        <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '12px', marginTop: '8px' }}>
          <button
            type="submit"
            className="btn btn-primary"
            style={{ padding: '0 20px', height: '40px', gap: '8px' }}
            disabled={saving}
          >
            {saving ? (
              <>
                <RefreshCw className="animate-spin" size={18} />
                Kaydediliyor...
              </>
            ) : (
              <>
                <Save size={18} />
                Sistem Anahtarlarını Veritabanına Kaydet
              </>
            )}
          </button>
        </div>
      </form>
    </div>
  );
}
