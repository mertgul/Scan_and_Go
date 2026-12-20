import React, { useState } from 'react';
import { signInWithEmailAndPassword } from 'firebase/auth';
import { doc, getDoc } from 'firebase/firestore';
import { auth, db } from '../firebase';
import { Lock, Mail, ShieldAlert } from 'lucide-react';

export default function Login() {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);

  const checkUserRoleAndLogin = async (userEmail, userPassword) => {
    setError('');
    setLoading(true);
    try {
      const userCredential = await signInWithEmailAndPassword(auth, userEmail, userPassword);
      const user = userCredential.user;

      // 1. Firebase Auth Custom Claims kontrolü (kriptografik JWT doğrulaması)
      const tokenResult = await user.getIdTokenResult(true);
      let role = tokenResult.claims.role;

      // 2. Custom Claims henüz token üzerinde yoksa Firestore dokümanından kontrol et
      if (!role) {
        const userDocRef = doc(db, 'users', user.uid);
        const userDoc = await getDoc(userDocRef);
        if (userDoc.exists()) {
          role = userDoc.data().role || 'customer';
        } else {
          role = 'customer';
        }
      }

      const isAuthorized = role === 'admin' || role === 'manager' || role === 'staff';

      if (!isAuthorized) {
        // Sign out unauthorized user
        await auth.signOut();
        setError('Yetkisiz Giriş: Bu panele sadece mağaza yöneticileri ve personeli erişebilir.');
      }
    } catch (err) {
      console.error(err);
      if (err.code === 'auth/user-not-found' || err.code === 'auth/wrong-password' || err.code === 'auth/invalid-credential') {
        setError('E-posta adresi veya şifre hatalı!');
      } else {
        setError('Giriş yapılırken bir hata oluştu: ' + err.message);
      }
    } finally {
      setLoading(false);
    }
  };

  const handleSubmit = (e) => {
    e.preventDefault();
    if (!email || !password) {
      setError('Lütfen e-posta ve şifre alanlarını doldurun.');
      return;
    }
    checkUserRoleAndLogin(email.trim(), password);
  };

  return (
    <div className="login-container">
      <div className="card login-card">
        <div className="login-brand">
          <div className="logo-icon">SG</div>
          <h2 className="login-title">Scan &amp; Go</h2>
          <p className="login-subtitle">Yönetim paneline giriş yapın</p>
        </div>

        {error && (
          <div className="alert alert-danger" style={{ marginBottom: '16px' }}>
            <ShieldAlert size={18} />
            <span>{error}</span>
          </div>
        )}

        <form onSubmit={handleSubmit} style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
          <div className="form-group">
            <label className="form-label" htmlFor="admin-email">E-posta Adresi</label>
            <div style={{ position: 'relative' }}>
              <Mail size={16} className="search-icon-inside" style={{ left: '12px' }} />
              <input
                id="admin-email"
                type="email"
                autoComplete="username"
                className="form-input"
                style={{ paddingLeft: '38px' }}
                placeholder="ornek@scanandgo.com"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                disabled={loading}
              />
            </div>
          </div>

          <div className="form-group">
            <label className="form-label" htmlFor="admin-password">Şifre</label>
            <div style={{ position: 'relative' }}>
              <Lock size={16} className="search-icon-inside" style={{ left: '12px' }} />
              <input
                id="admin-password"
                type="password"
                autoComplete="current-password"
                className="form-input"
                style={{ paddingLeft: '38px' }}
                placeholder="••••••••"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                disabled={loading}
              />
            </div>
          </div>

          <button
            type="submit"
            className="btn btn-primary"
            style={{ width: '100%', marginTop: '4px' }}
            disabled={loading}
          >
            {loading ? 'Giriş yapılıyor...' : 'Giriş Yap'}
          </button>
        </form>

        <p className="login-footer">
          Bu panel yalnızca yetkili mağaza yöneticileri ve personeli içindir.
        </p>
      </div>
    </div>
  );
}
