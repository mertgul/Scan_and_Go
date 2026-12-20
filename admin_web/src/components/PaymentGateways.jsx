import React, { useState, useEffect, useRef } from 'react';
import { doc, getDoc, setDoc, serverTimestamp } from 'firebase/firestore';
import { httpsCallable } from 'firebase/functions';
import { db, functions, auth } from '../firebase';
import {
  CreditCard,
  ShieldCheck,
  Save,
  RefreshCw,
  Check,
  AlertTriangle,
  Copy,
  Smartphone,
  Lock,
  Globe
} from 'lucide-react';

const DEFAULT_GATEWAYS = {
  defaultProvider: 'stripe',
  stripe: { enabled: true, mode: 'sandbox', publishableKey: '', label: 'Stripe' },
  iyzico: { enabled: true, mode: 'sandbox', baseUrl: 'https://sandbox-api.iyzipay.com', label: 'iyzico' },
  paytr: { enabled: true, mode: 'sandbox', merchantId: '', label: 'PayTR' },
  applePay: {
    enabled: true,
    merchantId: 'merchant.com.scanandgo.app',
    merchantName: 'Scan & Go',
    countryCode: 'TR',
    currencyCode: 'TRY',
  },
  googlePay: {
    enabled: true,
    environment: 'TEST',
    merchantId: '01234567890123456789',
    merchantName: 'Scan & Go',
    gateway: 'stripe',
    gatewayMerchantId: '',
    countryCode: 'TR',
    currencyCode: 'TRY',
  },
};

export default function PaymentGateways({ userRole }) {
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [saveSuccess, setSaveSuccess] = useState(false);
  const [errorMsg, setErrorMsg] = useState('');
  const [copiedKey, setCopiedKey] = useState(null);

  // Public gateway settings (stored in Firestore system/payment_gateways)
  const [config, setConfig] = useState(DEFAULT_GATEWAYS);

  // Masked secret statuses returned by Cloud Function (raw secrets NEVER returned to browser)
  const [secretsStatus, setSecretsStatus] = useState({
    stripe: { hasSecretKey: false, maskedSecretKey: '', hasWebhookSecret: false, maskedWebhookSecret: '' },
    iyzico: { hasApiKey: false, maskedApiKey: '', hasSecretKey: false, maskedSecretKey: '' },
    paytr: { hasMerchantKey: false, maskedMerchantKey: '', hasMerchantSalt: false, maskedMerchantSalt: '' },
  });

  // New secret inputs (write-only; sent only if user types a new value)
  const [secretInputs, setSecretInputs] = useState({
    stripeSecretKey: '',
    stripeWebhookSecret: '',
    iyzicoApiKey: '',
    iyzicoSecretKey: '',
    paytrMerchantKey: '',
    paytrMerchantSalt: '',
  });

  const copyTimeoutRef = useRef(null);
  const saveTimeoutRef = useRef(null);

  const projectId = String(import.meta.env.VITE_FIREBASE_PROJECT_ID || '').trim();
  const webhookBase = projectId
    ? `https://us-central1-${projectId}.cloudfunctions.net/paymentWebhook`
    : '';

  useEffect(() => {
    loadAll();
    return () => {
      if (copyTimeoutRef.current) clearTimeout(copyTimeoutRef.current);
      if (saveTimeoutRef.current) clearTimeout(saveTimeoutRef.current);
    };
  }, []);

  const loadAll = async () => {
    setLoading(true);
    setErrorMsg('');
    try {
      const snap = await getDoc(doc(db, 'system', 'payment_gateways'));
      if (snap.exists()) {
        const d = snap.data() || {};
        setConfig({
          defaultProvider: d.defaultProvider || DEFAULT_GATEWAYS.defaultProvider,
          stripe: { ...DEFAULT_GATEWAYS.stripe, ...(d.stripe || {}) },
          iyzico: { ...DEFAULT_GATEWAYS.iyzico, ...(d.iyzico || {}) },
          paytr: { ...DEFAULT_GATEWAYS.paytr, ...(d.paytr || {}) },
          applePay: { ...DEFAULT_GATEWAYS.applePay, ...(d.applePay || {}) },
          googlePay: { ...DEFAULT_GATEWAYS.googlePay, ...(d.googlePay || {}) },
        });
      }

      try {
        const statusFn = httpsCallable(functions, 'adminGetPaymentSecretsStatus');
        const res = await statusFn();
        if (res.data) setSecretsStatus(res.data);
      } catch (statusErr) {
        console.warn('[PaymentGateways] Gizli anahtar durumu okunamadı (Cloud Function deploy edilmemiş olabilir):', statusErr.message);
      }
    } catch (err) {
      console.error('[PaymentGateways] Yükleme hatası:', err);
      setErrorMsg('Ödeme ayarları yüklenemedi: ' + err.message);
    } finally {
      setLoading(false);
    }
  };

  const copyText = (text, key) => {
    if (!text) return;
    navigator.clipboard.writeText(text);
    setCopiedKey(key);
    if (copyTimeoutRef.current) clearTimeout(copyTimeoutRef.current);
    copyTimeoutRef.current = setTimeout(() => setCopiedKey(null), 2000);
  };

  const updateSection = (section, field, value) => {
    setConfig((prev) => ({
      ...prev,
      [section]: {
        ...prev[section],
        [field]: value,
      },
    }));
  };

  const handleSaveAll = async (e) => {
    e.preventDefault();
    if (userRole !== 'admin') {
      setErrorMsg('Yalnızca sistem yöneticileri (admin) ödeme sağlayıcılarını düzenleyebilir.');
      return;
    }

    setSaving(true);
    setErrorMsg('');
    setSaveSuccess(false);

    try {
      // 1. Public ayarları Firestore system/payment_gateways dokümanına kaydet
      await setDoc(
        doc(db, 'system', 'payment_gateways'),
        {
          defaultProvider: config.defaultProvider,
          stripe: {
            enabled: Boolean(config.stripe.enabled),
            mode: config.stripe.mode,
            publishableKey: String(config.stripe.publishableKey || '').trim(),
            label: 'Stripe',
          },
          iyzico: {
            enabled: Boolean(config.iyzico.enabled),
            mode: config.iyzico.mode,
            baseUrl:
              config.iyzico.mode === 'live'
                ? 'https://api.iyzipay.com'
                : 'https://sandbox-api.iyzipay.com',
            label: 'iyzico',
          },
          paytr: {
            enabled: Boolean(config.paytr.enabled),
            mode: config.paytr.mode,
            merchantId: String(config.paytr.merchantId || '').trim(),
            label: 'PayTR',
          },
          applePay: {
            enabled: Boolean(config.applePay.enabled),
            merchantId: String(config.applePay.merchantId || '').trim(),
            merchantName: String(config.applePay.merchantName || 'Scan & Go').trim(),
            countryCode: String(config.applePay.countryCode || 'TR').trim().toUpperCase(),
            currencyCode: String(config.applePay.currencyCode || 'TRY').trim().toUpperCase(),
          },
          googlePay: {
            enabled: Boolean(config.googlePay.enabled),
            environment: config.googlePay.environment === 'PRODUCTION' ? 'PRODUCTION' : 'TEST',
            merchantId: String(config.googlePay.merchantId || '').trim(),
            merchantName: String(config.googlePay.merchantName || 'Scan & Go').trim(),
            gateway: config.googlePay.gateway || 'stripe',
            gatewayMerchantId: String(config.googlePay.gatewayMerchantId || '').trim(),
            countryCode: String(config.googlePay.countryCode || 'TR').trim().toUpperCase(),
            currencyCode: String(config.googlePay.currencyCode || 'TRY').trim().toUpperCase(),
          },
          updatedAt: serverTimestamp(),
          updatedBy: auth.currentUser?.email || 'admin',
        },
        { merge: true }
      );

      // 2. Girilmiş gizli anahtarlar varsa Cloud Function üzerinden sunucu-yalnız kasaya kaydet
      const nonEmptySecrets = Object.fromEntries(
        Object.entries(secretInputs).filter(([, v]) => typeof v === 'string' && v.trim().length > 0)
      );
      if (Object.keys(nonEmptySecrets).length > 0) {
        const saveSecretsFn = httpsCallable(functions, 'adminSavePaymentSecrets');
        await saveSecretsFn(nonEmptySecrets);
        setSecretInputs({
          stripeSecretKey: '',
          stripeWebhookSecret: '',
          iyzicoApiKey: '',
          iyzicoSecretKey: '',
          paytrMerchantKey: '',
          paytrMerchantSalt: '',
        });
        const statusFn = httpsCallable(functions, 'adminGetPaymentSecretsStatus');
        const statusRes = await statusFn();
        if (statusRes.data) setSecretsStatus(statusRes.data);
      }

      setSaveSuccess(true);
      if (saveTimeoutRef.current) clearTimeout(saveTimeoutRef.current);
      saveTimeoutRef.current = setTimeout(() => setSaveSuccess(false), 4000);
    } catch (err) {
      console.error('[PaymentGateways] Kaydetme hatası:', err);
      setErrorMsg('Ayarlar kaydedilemedi: ' + err.message);
    } finally {
      setSaving(false);
    }
  };

  if (loading) {
    return (
      <div className="card card-glass" style={{ padding: '40px', textAlign: 'center' }}>
        <RefreshCw className="animate-spin" size={32} style={{ margin: '0 auto 16px', color: 'var(--primary)' }} />
        <p style={{ color: 'var(--text-secondary)', fontWeight: '600' }}>Ödeme Sağlayıcıları Yükleniyor...</p>
      </div>
    );
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
      <div className="card" style={{ padding: '18px 20px' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
            <div style={{
              width: '38px',
              height: '38px',
              borderRadius: 'var(--radius-sm)',
              backgroundColor: 'var(--primary-light)',
              color: 'var(--primary)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center'
            }}>
              <CreditCard size={19} />
            </div>
            <div>
              <h2 style={{ fontSize: '15px', fontWeight: 700, margin: 0 }}>Ödeme Sistemleri (Stripe, iyzico, PayTR, Apple/Google Pay)</h2>
              <p style={{ color: 'var(--text-muted)', fontSize: '12.5px', margin: '2px 0 0' }}>
                Aktif ödeme yöntemlerini, Sandbox/Canlı modunu ve gizli anahtarları buradan yönetin.
              </p>
            </div>
          </div>
          <span className="badge badge-success">
            <ShieldCheck size={13} /> Sunucu Secret Korumalı
          </span>
        </div>

        <div className="alert alert-info" style={{ marginTop: '14px', marginBottom: 0 }}>
          <Lock size={16} />
          <div>
            <strong>Güvenlik Mimarisi:</strong> Gizli anahtarlar (<code>sk_...</code>, iyzico Secret, PayTR Key/Salt) tarayıcıya geri okunmayan sunucu-yalnız <code>system/payment_secrets</code> kasasına kaydedilir. Mobil müşteriler yalnızca aktif sağlayıcı listesini ve public anahtarları görür.
          </div>
        </div>
      </div>

      {saveSuccess && (
        <div className="alert alert-success">
          <Check size={16} />
          <span>Ödeme sağlayıcısı ayarları ve gizli anahtarlar başarıyla kaydedildi.</span>
        </div>
      )}

      {errorMsg && (
        <div className="alert alert-danger">
          <AlertTriangle size={16} />
          <span>{errorMsg}</span>
        </div>
      )}

      <form onSubmit={handleSaveAll} style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
        {/* Varsayılan Sağlayıcı */}
        <div className="card" style={{ padding: '20px' }}>
          <label className="form-label" htmlFor="default-provider">Varsayılan Kart Ödeme Sağlayıcısı</label>
          <select
            id="default-provider"
            className="form-input"
            value={config.defaultProvider}
            onChange={(e) => setConfig((prev) => ({ ...prev, defaultProvider: e.target.value }))}
          >
            <option value="stripe">Stripe</option>
            <option value="iyzico">iyzico</option>
            <option value="paytr">PayTR</option>
          </select>
        </div>

        {/* Stripe */}
        <div className="card" style={{ padding: '20px', display: 'flex', flexDirection: 'column', gap: '14px' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '10px' }}>
            <h3 style={{ margin: 0, fontSize: '15px', fontWeight: 700 }}>Stripe</h3>
            <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
              <select
                className="form-input"
                style={{ width: '130px' }}
                value={config.stripe.mode}
                onChange={(e) => updateSection('stripe', 'mode', e.target.value)}
              >
                <option value="sandbox">Sandbox (Test)</option>
                <option value="live">Canlı (Live)</option>
              </select>
              <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '13px', fontWeight: 600 }}>
                <input
                  type="checkbox"
                  checked={config.stripe.enabled}
                  onChange={(e) => updateSection('stripe', 'enabled', e.target.checked)}
                />
                Aktif
              </label>
            </div>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))', gap: '14px' }}>
            <div>
              <label className="form-label">Publishable Key (Public)</label>
              <input
                type="text"
                className="form-input"
                style={{ fontFamily: 'var(--font-mono)' }}
                placeholder="pk_test_... / pk_live_..."
                value={config.stripe.publishableKey}
                onChange={(e) => updateSection('stripe', 'publishableKey', e.target.value)}
              />
            </div>
            <div>
              <label className="form-label">
                Secret Key {secretsStatus.stripe.hasSecretKey && <span className="badge badge-success">{secretsStatus.stripe.maskedSecretKey}</span>}
              </label>
              <input
                type="password"
                className="form-input"
                style={{ fontFamily: 'var(--font-mono)' }}
                placeholder={secretsStatus.stripe.hasSecretKey ? 'Değiştirmek için yeni değer girin' : 'sk_test_... / sk_live_...'}
                value={secretInputs.stripeSecretKey}
                onChange={(e) => setSecretInputs((p) => ({ ...p, stripeSecretKey: e.target.value }))}
              />
            </div>
            <div>
              <label className="form-label">
                Webhook Signing Secret {secretsStatus.stripe.hasWebhookSecret && <span className="badge badge-success">{secretsStatus.stripe.maskedWebhookSecret}</span>}
              </label>
              <input
                type="password"
                className="form-input"
                style={{ fontFamily: 'var(--font-mono)' }}
                placeholder={secretsStatus.stripe.hasWebhookSecret ? 'Değiştirmek için yeni değer girin' : 'whsec_...'}
                value={secretInputs.stripeWebhookSecret}
                onChange={(e) => setSecretInputs((p) => ({ ...p, stripeWebhookSecret: e.target.value }))}
              />
            </div>
          </div>
        </div>

        {/* iyzico */}
        <div className="card" style={{ padding: '20px', display: 'flex', flexDirection: 'column', gap: '14px' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '10px' }}>
            <h3 style={{ margin: 0, fontSize: '15px', fontWeight: 700 }}>iyzico</h3>
            <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
              <select
                className="form-input"
                style={{ width: '130px' }}
                value={config.iyzico.mode}
                onChange={(e) => updateSection('iyzico', 'mode', e.target.value)}
              >
                <option value="sandbox">Sandbox (Test)</option>
                <option value="live">Canlı (Live)</option>
              </select>
              <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '13px', fontWeight: 600 }}>
                <input
                  type="checkbox"
                  checked={config.iyzico.enabled}
                  onChange={(e) => updateSection('iyzico', 'enabled', e.target.checked)}
                />
                Aktif
              </label>
            </div>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))', gap: '14px' }}>
            <div>
              <label className="form-label">
                iyzico API Key {secretsStatus.iyzico.hasApiKey && <span className="badge badge-success">{secretsStatus.iyzico.maskedApiKey}</span>}
              </label>
              <input
                type="password"
                className="form-input"
                style={{ fontFamily: 'var(--font-mono)' }}
                placeholder={secretsStatus.iyzico.hasApiKey ? 'Değiştirmek için yeni değer girin' : 'sandbox-...'}
                value={secretInputs.iyzicoApiKey}
                onChange={(e) => setSecretInputs((p) => ({ ...p, iyzicoApiKey: e.target.value }))}
              />
            </div>
            <div>
              <label className="form-label">
                iyzico Secret Key {secretsStatus.iyzico.hasSecretKey && <span className="badge badge-success">{secretsStatus.iyzico.maskedSecretKey}</span>}
              </label>
              <input
                type="password"
                className="form-input"
                style={{ fontFamily: 'var(--font-mono)' }}
                placeholder={secretsStatus.iyzico.hasSecretKey ? 'Değiştirmek için yeni değer girin' : 'sandbox-...'}
                value={secretInputs.iyzicoSecretKey}
                onChange={(e) => setSecretInputs((p) => ({ ...p, iyzicoSecretKey: e.target.value }))}
              />
            </div>
          </div>
        </div>

        {/* PayTR */}
        <div className="card" style={{ padding: '20px', display: 'flex', flexDirection: 'column', gap: '14px' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '10px' }}>
            <h3 style={{ margin: 0, fontSize: '15px', fontWeight: 700 }}>PayTR</h3>
            <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
              <select
                className="form-input"
                style={{ width: '130px' }}
                value={config.paytr.mode}
                onChange={(e) => updateSection('paytr', 'mode', e.target.value)}
              >
                <option value="sandbox">Sandbox (Test)</option>
                <option value="live">Canlı (Live)</option>
              </select>
              <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '13px', fontWeight: 600 }}>
                <input
                  type="checkbox"
                  checked={config.paytr.enabled}
                  onChange={(e) => updateSection('paytr', 'enabled', e.target.checked)}
                />
                Aktif
              </label>
            </div>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))', gap: '14px' }}>
            <div>
              <label className="form-label">Merchant ID</label>
              <input
                type="text"
                className="form-input"
                style={{ fontFamily: 'var(--font-mono)' }}
                placeholder="Mağaza No (örn: 123456)"
                value={config.paytr.merchantId}
                onChange={(e) => updateSection('paytr', 'merchantId', e.target.value)}
              />
            </div>
            <div>
              <label className="form-label">
                Merchant Key {secretsStatus.paytr.hasMerchantKey && <span className="badge badge-success">{secretsStatus.paytr.maskedMerchantKey}</span>}
              </label>
              <input
                type="password"
                className="form-input"
                style={{ fontFamily: 'var(--font-mono)' }}
                placeholder={secretsStatus.paytr.hasMerchantKey ? 'Değiştirmek için yeni değer girin' : 'PayTR Mağaza Parolası'}
                value={secretInputs.paytrMerchantKey}
                onChange={(e) => setSecretInputs((p) => ({ ...p, paytrMerchantKey: e.target.value }))}
              />
            </div>
            <div>
              <label className="form-label">
                Merchant Salt {secretsStatus.paytr.hasMerchantSalt && <span className="badge badge-success">{secretsStatus.paytr.maskedMerchantSalt}</span>}
              </label>
              <input
                type="password"
                className="form-input"
                style={{ fontFamily: 'var(--font-mono)' }}
                placeholder={secretsStatus.paytr.hasMerchantSalt ? 'Değiştirmek için yeni değer girin' : 'PayTR Gizli Tuz'}
                value={secretInputs.paytrMerchantSalt}
                onChange={(e) => setSecretInputs((p) => ({ ...p, paytrMerchantSalt: e.target.value }))}
              />
            </div>
          </div>
        </div>

        {/* Apple Pay & Google Pay */}
        <div className="card" style={{ padding: '20px', display: 'flex', flexDirection: 'column', gap: '16px' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <Smartphone size={18} style={{ color: 'var(--primary)' }} />
            <h3 style={{ margin: 0, fontSize: '15px', fontWeight: 700 }}>Apple Pay &amp; Google Pay (Biyometrik Tek Dokunuşlu Ödeme)</h3>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(280px, 1fr))', gap: '16px' }}>
            {/* Apple Pay */}
            <div style={{ padding: '14px', borderRadius: '12px', border: '1px solid var(--border-color)', display: 'flex', flexDirection: 'column', gap: '10px' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <strong>Apple Pay (iOS)</strong>
                <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '13px' }}>
                  <input
                    type="checkbox"
                    checked={config.applePay.enabled}
                    onChange={(e) => updateSection('applePay', 'enabled', e.target.checked)}
                  />
                  Aktif
                </label>
              </div>
              <div>
                <label className="form-label">Apple Merchant ID</label>
                <input
                  type="text"
                  className="form-input"
                  value={config.applePay.merchantId}
                  onChange={(e) => updateSection('applePay', 'merchantId', e.target.value)}
                />
              </div>
              <div>
                <label className="form-label">Görünen Mağaza Adı</label>
                <input
                  type="text"
                  className="form-input"
                  value={config.applePay.merchantName}
                  onChange={(e) => updateSection('applePay', 'merchantName', e.target.value)}
                />
              </div>
            </div>

            {/* Google Pay */}
            <div style={{ padding: '14px', borderRadius: '12px', border: '1px solid var(--border-color)', display: 'flex', flexDirection: 'column', gap: '10px' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <strong>Google Pay (Android)</strong>
                <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '13px' }}>
                  <input
                    type="checkbox"
                    checked={config.googlePay.enabled}
                    onChange={(e) => updateSection('googlePay', 'enabled', e.target.checked)}
                  />
                  Aktif
                </label>
              </div>
              <div>
                <label className="form-label">Ortam (Environment)</label>
                <select
                  className="form-input"
                  value={config.googlePay.environment}
                  onChange={(e) => updateSection('googlePay', 'environment', e.target.value)}
                >
                  <option value="TEST">TEST (Sandbox)</option>
                  <option value="PRODUCTION">PRODUCTION (Canlı)</option>
                </select>
              </div>
              <div>
                <label className="form-label">Google Pay Merchant ID</label>
                <input
                  type="text"
                  className="form-input"
                  value={config.googlePay.merchantId}
                  onChange={(e) => updateSection('googlePay', 'merchantId', e.target.value)}
                />
              </div>
              <div>
                <label className="form-label">Token İşleyici Sağlayıcı (Gateway)</label>
                <select
                  className="form-input"
                  value={config.googlePay.gateway}
                  onChange={(e) => updateSection('googlePay', 'gateway', e.target.value)}
                >
                  <option value="stripe">stripe</option>
                  <option value="iyzico">iyzico</option>
                  <option value="paytr">paytr</option>
                </select>
              </div>
            </div>
          </div>
        </div>

        {/* Webhook URL Bilgi Kartı */}
        <div className="card" style={{ padding: '20px', display: 'flex', flexDirection: 'column', gap: '10px' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <Globe size={17} style={{ color: 'var(--primary)' }} />
            <h3 style={{ margin: 0, fontSize: '14px', fontWeight: 700 }}>Webhook / Callback Bildirim Adresleri</h3>
          </div>
          {!webhookBase ? (
            <div className="alert alert-warning" style={{ margin: 0 }}>
              <AlertTriangle size={16} />
              <span>
                <code>VITE_FIREBASE_PROJECT_ID</code> ortam değişkeni tanımlı olmadığı için webhook/callback adresleri oluşturulamadı. Lütfen <code>admin_web/.env</code> dosyanızı yapılandırın.
              </span>
            </div>
          ) : (
            ['stripe', 'iyzico', 'paytr'].map((prov) => {
              const url = `${webhookBase}?provider=${prov}`;
              return (
                <div key={prov} style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <span className="badge badge-secondary" style={{ minWidth: '64px', textAlign: 'center' }}>{prov.toUpperCase()}</span>
                  <input type="text" readOnly className="form-input" style={{ fontFamily: 'var(--font-mono)', fontSize: '12px' }} value={url} />
                  <button type="button" className="btn btn-secondary" onClick={() => copyText(url, prov)}>
                    {copiedKey === prov ? <Check size={15} /> : <Copy size={15} />}
                  </button>
                </div>
              );
            })
          )}
        </div>

        <div style={{ display: 'flex', justifyContent: 'flex-end' }}>
          <button type="submit" className="btn btn-primary" style={{ height: '42px', padding: '0 22px', gap: '8px' }} disabled={saving}>
            {saving ? <RefreshCw className="animate-spin" size={18} /> : <Save size={18} />}
            {saving ? 'Kaydediliyor...' : 'Ödeme Sağlayıcı Ayarlarını Kaydet'}
          </button>
        </div>
      </form>
    </div>
  );
}
