import React, { Suspense, lazy, useState, useEffect, useRef } from 'react';
import { onAuthStateChanged, signOut } from 'firebase/auth';
import { doc, getDoc, collection, onSnapshot } from 'firebase/firestore';
import { auth, db } from './firebase';
import Login from './components/Login';
import ErrorBoundary from './components/common/ErrorBoundary';
import ShortcutsHelp from './components/common/ShortcutsHelp';
import { logAdminAction } from './services/adminService';

const Dashboard = lazy(() => import('./components/Dashboard'));
const Products = lazy(() => import('./components/Products'));
const Transactions = lazy(() => import('./components/Transactions'));
const Coupons = lazy(() => import('./components/Coupons'));
const UsersPanel = lazy(() => import('./components/Users'));
const Stores = lazy(() => import('./components/Stores'));
const Refunds = lazy(() => import('./components/Refunds'));
const SharedCarts = lazy(() => import('./components/SharedCarts'));
const SharedLists = lazy(() => import('./components/SharedLists'));
const AccessLogs = lazy(() => import('./components/AccessLogs'));
const ApiKeysManager = lazy(() => import('./components/ApiKeysManager'));
const PaymentGateways = lazy(() => import('./components/PaymentGateways'));
import {
  LayoutDashboard,
  ShoppingBag,
  Receipt,
  Tag,
  LogOut,
  Sun,
  Moon,
  User,
  ShieldCheck,
  Users as UsersIcon,
  MapPin,
  RotateCcw,
  ShoppingCart,
  ListChecks,
  Key,
  CreditCard,
  Menu,
  X,
  ScrollText,
  Keyboard
} from 'lucide-react';

/**
 * Panel sekmelerinin başlık ve açıklamaları.
 * Aynı bilgi hem üst çubukta hem de kenar çubuğunda tutarlı görünür.
 */
const PAGE_META = {
  dashboard: {
    title: 'Yönetici Paneli',
    subtitle: 'Mağaza performansı, satışlar ve operasyonel uyarılar'
  },
  products: {
    title: 'Ürün Envanteri',
    subtitle: 'Ürünleri, fiyatları ve stok durumunu yönetin'
  },
  transactions: {
    title: 'Satış Fişleri',
    subtitle: 'Tamamlanan işlemleri görüntüleyin ve denetleyin'
  },
  users: {
    title: 'Üye Yönetimi',
    subtitle: 'Üye rolleri, cüzdan bakiyeleri ve sadakat puanları'
  },
  coupons: {
    title: 'İndirim Kuponları',
    subtitle: 'Kampanya kuponlarını oluşturun ve yönetin'
  },
  stores: {
    title: 'Şube Ayarları',
    subtitle: 'Şubeler, konum ve mağaza haritası yerleşimleri'
  },
  refunds: {
    title: 'İade Talepleri',
    subtitle: 'İade başvurularını inceleyin ve sonuçlandırın'
  },
  shared_carts: {
    title: 'Grup Alışverişleri',
    subtitle: 'Canlı grup sepetlerini izleyin ve müdahale edin'
  },
  shared_lists: {
    title: 'Ortak Listeler',
    subtitle: 'Gerçek zamanlı paylaşılan alışveriş listelerini izleyin'
  },
  access_logs: {
    title: 'Erişim Kayıtları',
    subtitle: 'Hangi rolün hangi verilere eriştiğini denetleyin'
  },
  api_keys: {
    title: 'API & Sistem Anahtarları',
    subtitle: 'Harici servis anahtarlarını güvenli şekilde yönetin'
  },
  payment_gateways: {
    title: 'Ödeme Sistemleri',
    subtitle: 'Stripe, iyzico, PayTR, Apple Pay ve Google Pay ayarları'
  }
};

export default function App() {
  const [user, setUser] = useState(null);
  const [role, setRole] = useState(null);
  const [displayName, setDisplayName] = useState('');
  const [authLoading, setAuthLoading] = useState(true);
  const [activeTab, setActiveTab] = useState('dashboard');
  const [isDarkMode, setIsDarkMode] = useState(false);
  const [mobileNavOpen, setMobileNavOpen] = useState(false);
  const [shortcutsOpen, setShortcutsOpen] = useState(false);
  const gPrefixRef = useRef(0);
  const loggedTabsRef = useRef(new Set());

  // Store management states
  const [stores, setStores] = useState([]);
  const [selectedStoreId, setSelectedStoreId] = useState('');

  useEffect(() => {
    // Check local storage for dark mode preference
    const storedTheme = localStorage.getItem('theme');
    if (storedTheme === 'dark') {
      setIsDarkMode(true);
      document.documentElement.classList.add('dark');
    }

    const unsubscribe = onAuthStateChanged(auth, async (currentUser) => {
      setAuthLoading(true);
      if (currentUser) {
        try {
          // 1. Firebase Auth Custom Claims (Öncelikli Kriptografik JWT Yetkilendirmesi)
          const tokenResult = await currentUser.getIdTokenResult(true);
          let userRole = tokenResult.claims.role;
          let name = currentUser.displayName || (currentUser.email ? currentUser.email.split('@')[0] : 'Yönetici');

          // 2. Geriye dönük uyumluluk için Firestore dokümanı (Custom Claims henüz senkronize edilmemişse)
          if (!userRole) {
            const docRef = doc(db, 'users', currentUser.uid);
            const docSnap = await getDoc(docRef);
            if (docSnap.exists()) {
              const data = docSnap.data();
              userRole = data.role || 'customer';
              name = data.displayName || data.username || name;
            } else {
              userRole = 'customer';
            }
          }

          if (userRole === 'admin' || userRole === 'manager' || userRole === 'staff') {
            setUser(currentUser);
            setRole(userRole);
            setDisplayName(name.toUpperCase());
            setActiveTab(userRole === 'staff' ? 'products' : 'dashboard');
          } else {
            console.warn(`Yetkisiz rol tespit edildi: '${userRole}'. Oturum kapatılıyor.`);
            await signOut(auth);
          }
        } catch (err) {
          console.error("Error checking role:", err);
          await signOut(auth);
        }
      } else {
        setUser(null);
        setRole(null);
      }
      setAuthLoading(false);
    });

    return () => unsubscribe();
  }, []);

  // Listen to stores
  useEffect(() => {
    if (!user) return;
    const unsub = onSnapshot(collection(db, 'stores'), (snapshot) => {
      const list = [];
      snapshot.forEach((docSnap) => {
        list.push({ id: docSnap.id, ...docSnap.data() });
      });
      setStores(list);
      if (list.length > 0) {
        setSelectedStoreId((prev) => prev || list[0].id);
      }
    }, (error) => {
      console.error('Error listening to stores:', error);
    });
    return () => unsub();
  }, [user]);

  // Veri erişim denetimi: yönetim ekranları ilk kez açıldığında audit log yaz.
  // Oturum başına sekme/rol kombinasyonu için tek kayıt oluşturulur.
  useEffect(() => {
    if (!user || !role) return;
    const auditedTabs = [
      'products',
      'transactions',
      'users',
      'coupons',
      'stores',
      'refunds',
      'shared_carts',
      'shared_lists',
      'access_logs',
      'api_keys',
    ];
    if (!auditedTabs.includes(activeTab)) return;

    const key = `${role}:${activeTab}`;
    if (loggedTabsRef.current.has(key)) return;
    loggedTabsRef.current.add(key);

    logAdminAction({
      action: 'DATA_VIEW',
      targetId: activeTab,
      details: { tab: activeTab, role },
    });
  }, [activeTab, user, role]);

  // Klavye kısayolları: / arama, g + harf sayfa geçişi, ? yardım, Esc kapat.
  useEffect(() => {
    const handleKeyDown = (event) => {
      const target = event.target;
      const isTyping =
        target instanceof HTMLElement &&
        (['INPUT', 'TEXTAREA', 'SELECT'].includes(target.tagName) ||
          target.isContentEditable);

      if (event.key === 'Escape') {
        if (shortcutsOpen) {
          setShortcutsOpen(false);
          return;
        }
        const closeButton = document.querySelector('[data-modal-close]');
        if (closeButton) {
          closeButton.click();
          return;
        }
        if (isTyping) target.blur();
        return;
      }

      if (event.key === '?' && !isTyping) {
        event.preventDefault();
        setShortcutsOpen((open) => !open);
        return;
      }

      if (isTyping) return;

      if (event.key === '/') {
        event.preventDefault();
        const searchInput = document.querySelector('input.search-input');
        if (searchInput) searchInput.focus();
        return;
      }

      if (event.key.toLowerCase() === 'g') {
        gPrefixRef.current = Date.now();
        return;
      }

      const prefixAge = Date.now() - gPrefixRef.current;
      if (gPrefixRef.current > 0 && prefixAge < 1500) {
        const staff = role === 'staff';
        const routes = {
          p: 'products',
          t: 'transactions',
          ...(staff
            ? {}
            : {
                r: 'refunds',
                c: 'coupons',
                u: 'users',
                s: 'stores',
                l: 'shared_lists',
                k: 'shared_carts',
                ...(role === 'admin' ? { a: 'access_logs' } : {}),
              }),
        };
        const destination = routes[event.key.toLowerCase()];
        if (destination) {
          event.preventDefault();
          setActiveTab(destination);
          setMobileNavOpen(false);
          gPrefixRef.current = 0;
        }
      }
    };

    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [role, shortcutsOpen]);

  const toggleTheme = () => {
    if (isDarkMode) {
      document.documentElement.classList.remove('dark');
      localStorage.setItem('theme', 'light');
      setIsDarkMode(false);
    } else {
      document.documentElement.classList.add('dark');
      localStorage.setItem('theme', 'dark');
      setIsDarkMode(true);
    }
  };

  const handleLogout = async () => {
    if (window.confirm('Oturumu kapatmak istediğinize emin misiniz?')) {
      await signOut(auth);
    }
  };

  const handleNavigate = (tabId) => {
    setActiveTab(tabId);
    setMobileNavOpen(false);
  };

  if (authLoading) {
    return (
      <div className="loading-screen">
        <div className="spinner" />
        <span>Yükleniyor...</span>
      </div>
    );
  }

  if (!user) {
    return <Login />;
  }

  const isStaff = role === 'staff';

  const getRoleLabel = () => {
    if (role === 'admin') return 'Yönetici';
    if (role === 'manager') return 'Müdür';
    if (role === 'staff') return 'Personel';
    return 'Görevli';
  };

  // Menü, rol bazlı olarak bölümlere ayrılır. Personel yalnızca operasyon
  // ekranlarını görür; yönetim bölümü tamamen gizlenir.
  const navSections = [
    {
      label: 'Genel',
      items: isStaff
        ? []
        : [{ id: 'dashboard', label: 'Panel Özet', icon: LayoutDashboard }]
    },
    {
      label: 'Operasyon',
      items: [
        { id: 'products', label: 'Ürün Yönetimi', icon: ShoppingBag },
        { id: 'transactions', label: 'İşlem Geçmişi', icon: Receipt },
        ...(isStaff
          ? []
          : [
              { id: 'refunds', label: 'İade Talepleri', icon: RotateCcw },
              { id: 'shared_carts', label: 'Grup Alışverişleri', icon: ShoppingCart },
              { id: 'shared_lists', label: 'Ortak Listeler', icon: ListChecks }
            ])
      ]
    },
    {
      label: 'Yönetim',
      items: isStaff
        ? []
        : [
            { id: 'users', label: 'Üye Yönetimi', icon: UsersIcon },
            { id: 'coupons', label: 'Kupon Yönetimi', icon: Tag },
            { id: 'stores', label: 'Şube Ayarları', icon: MapPin },
            ...(role === 'admin'
              ? [
                  { id: 'access_logs', label: 'Erişim Kayıtları', icon: ScrollText },
                  { id: 'payment_gateways', label: 'Ödeme Sistemleri', icon: CreditCard },
                  { id: 'api_keys', label: 'API & Sistem Anahtarları', icon: Key }
                ]
              : [])
          ]
    }
  ].filter((section) => section.items.length > 0);

  const meta = PAGE_META[activeTab] || PAGE_META.dashboard;

  const showStoreSelector =
    activeTab !== 'users' &&
    activeTab !== 'stores' &&
    activeTab !== 'coupons' &&
    activeTab !== 'refunds' &&
    activeTab !== 'shared_carts' &&
    activeTab !== 'shared_lists' &&
    activeTab !== 'access_logs' &&
    activeTab !== 'payment_gateways' &&
    activeTab !== 'api_keys' &&
    stores.length > 0;

  return (
    <div className="app-container">
      {/* Sidebar Navigation */}
      <aside className={`sidebar ${mobileNavOpen ? 'open' : ''}`}>
        <div className="sidebar-header">
          <div className="logo-icon">SG</div>
          <div className="brand-text">
            <span className="logo-text">Scan &amp; Go</span>
            <span className="brand-sub">Yönetim Konsolu</span>
          </div>
        </div>

        <nav style={{ flexGrow: 1, overflowY: 'auto' }} aria-label="Ana menü">
          {navSections.map((section) => (
            <div className="menu-section" key={section.label}>
              <span className="menu-section-label">{section.label}</span>
              <ul className="sidebar-menu">
                {section.items.map((item) => {
                  const Icon = item.icon;
                  return (
                    <li
                      key={item.id}
                      className={`menu-item ${activeTab === item.id ? 'active' : ''}`}
                      onClick={() => handleNavigate(item.id)}
                    >
                      <Icon size={18} />
                      <span>{item.label}</span>
                    </li>
                  );
                })}
              </ul>
            </div>
          ))}
        </nav>

        <div className="sidebar-footer">
          <div className="user-info">
            <div className="user-avatar"><User size={17} /></div>
            <div className="user-details">
              <span className="user-name">{displayName}</span>
              <span className="user-role" style={{ display: 'flex', alignItems: 'center', gap: '4px' }}>
                <ShieldCheck size={11} style={{ color: 'var(--success)' }} /> {getRoleLabel()}
              </span>
            </div>
          </div>
          <button className="btn btn-secondary logout-btn" onClick={handleLogout}>
            <LogOut size={15} /> Oturumu Kapat
          </button>
        </div>
      </aside>

      {mobileNavOpen && (
        <div className="nav-scrim" onClick={() => setMobileNavOpen(false)} />
      )}

      {/* Main Panel Viewport */}
      <main className="main-content">
        <header className="navbar">
          <div className="navbar-left">
            <button
              className="btn btn-secondary btn-icon menu-toggle"
              onClick={() => setMobileNavOpen((open) => !open)}
              aria-label="Menüyü aç veya kapat"
            >
              {mobileNavOpen ? <X size={18} /> : <Menu size={18} />}
            </button>
            <div>
              <h1 className="navbar-title">{meta.title}</h1>
              <p className="page-subtitle">{meta.subtitle}</p>
            </div>
          </div>

          <div className="navbar-actions">
            {/* Store Dropdown Selector */}
            {showStoreSelector && (
              <div className="store-select">
                <span className="store-select-label">Şube</span>
                <select
                  value={selectedStoreId}
                  onChange={(e) => setSelectedStoreId(e.target.value)}
                  aria-label="Şube seçimi"
                >
                  {stores.map((s) => (
                    <option key={s.id} value={s.id}>{s.name}</option>
                  ))}
                </select>
              </div>
            )}

            <button
              className="btn btn-secondary btn-icon"
              onClick={() => setShortcutsOpen(true)}
              title="Klavye kısayolları (?)"
              aria-label="Klavye kısayollarını göster"
            >
              <Keyboard size={18} />
            </button>

            <button
              className="btn btn-secondary btn-icon theme-toggle"
              onClick={toggleTheme}
              title="Tema Değiştir"
              aria-label="Tema değiştir"
            >
              {isDarkMode ? <Sun size={18} style={{ color: '#fbbf24' }} /> : <Moon size={18} />}
            </button>
          </div>
        </header>

        {/* Tab Routing */}
        <section style={{ display: 'flex', flexDirection: 'column', flexGrow: 1 }}>
          <ErrorBoundary key={activeTab}>
            <Suspense
              fallback={
                <div className="loading-state">
                  <div className="spinner" />
                </div>
              }
            >
              {activeTab === 'dashboard' && !isStaff && (
                <Dashboard selectedStoreId={selectedStoreId} onViewAllTransactions={() => setActiveTab('transactions')} />
              )}
              {activeTab === 'products' && (
                <Products userRole={role} selectedStoreId={selectedStoreId} />
              )}
              {activeTab === 'transactions' && (
                <Transactions userRole={role} selectedStoreId={selectedStoreId} />
              )}
              {activeTab === 'coupons' && !isStaff && (
                <Coupons userRole={role} />
              )}
              {activeTab === 'users' && !isStaff && (
                <UsersPanel userRole={role} />
              )}
              {activeTab === 'stores' && !isStaff && (
                <Stores userRole={role} />
              )}
              {activeTab === 'refunds' && !isStaff && (
                <Refunds userRole={role} />
              )}
              {activeTab === 'shared_carts' && !isStaff && (
                <SharedCarts />
              )}
              {activeTab === 'shared_lists' && !isStaff && (
                <SharedLists />
              )}
              {activeTab === 'access_logs' && role === 'admin' && (
                <AccessLogs userRole={role} />
              )}
              {activeTab === 'payment_gateways' && role === 'admin' && (
                <PaymentGateways userRole={role} />
              )}
              {activeTab === 'api_keys' && role === 'admin' && (
                <ApiKeysManager userRole={role} />
              )}
            </Suspense>
          </ErrorBoundary>
        </section>
      </main>

      {shortcutsOpen && (
        <ShortcutsHelp onClose={() => setShortcutsOpen(false)} />
      )}
    </div>
  );
}
