import React, { useState, useEffect } from 'react';
import { collection, onSnapshot, query, orderBy, limit, doc, updateDoc } from 'firebase/firestore';
import { db } from '../firebase';
import { Users, ShoppingCart, Store, CreditCard, Lock, Unlock, ShieldAlert, Search } from 'lucide-react';
import EmptyState from './common/EmptyState';

export default function SharedCarts() {
  const [carts, setCarts] = useState([]);
  const [loading, setLoading] = useState(true);
  const [selectedCart, setSelectedCart] = useState(null);
  const [statusFilter, setStatusFilter] = useState('all');
  const [storeFilter, setStoreFilter] = useState('all');
  const [searchQuery, setSearchQuery] = useState('');

  useEffect(() => {
    const q = query(collection(db, 'shared_carts'), orderBy('createdAt', 'desc'), limit(200));
    const unsub = onSnapshot(q, (snapshot) => {
      const list = [];
      snapshot.forEach((doc) => {
        list.push({ id: doc.id, ...doc.data() });
      });
      setCarts(list);
      setLoading(false);
    }, (err) => {
      console.error("Error loading shared carts:", err);
      setLoading(false);
    });

    return () => unsub();
  }, []);

  const handleToggleLock = async (cart) => {
    const newLock = !cart.isLocked;
    try {
      await updateDoc(doc(db, 'shared_carts', cart.id), {
        isLocked: newLock,
      });
      setSelectedCart((prev) => prev && prev.id === cart.id ? { ...prev, isLocked: newLock } : prev);
    } catch (err) {
      console.error("Error toggling cart lock:", err);
      alert("Kilit durumu değiştirilemedi: " + err.message);
    }
  };

  const handleCancelCart = async (cart) => {
    if (!window.confirm(`"${cart.code}" kodlu grup sepetini sonlandırmak/iptal etmek istediğinize emin misiniz?`)) return;
    try {
      await updateDoc(doc(db, 'shared_carts', cart.id), {
        status: 'cancelled',
        isLocked: true,
      });
      setSelectedCart(null);
    } catch (err) {
      console.error("Error cancelling cart:", err);
      alert("Grup sepeti iptal edilemedi: " + err.message);
    }
  };

  const getStatusBadgeClass = (status) => {
    switch (status) {
      case 'active':
        return 'badge-warning'; // Yellow for active shopping
      case 'checking_out':
        return 'badge-primary'; // Blue for checkout phase
      case 'completed':
        return 'badge-success'; // Green for finished
      case 'cancelled':
        return 'badge-danger';  // Red for cancelled
      default:
        return 'badge-secondary';
    }
  };

  const getStatusText = (status) => {
    switch (status) {
      case 'active':
        return 'Alışveriş Sürüyor';
      case 'checking_out':
        return 'Ödeme Aşamasında';
      case 'completed':
        return 'Ödendi / Tamamlandı';
      case 'cancelled':
        return 'İptal Edildi';
      default:
        return 'Bilinmiyor';
    }
  };

  const getSplitTypeText = (type) => {
    switch (type) {
      case 'equal':
        return 'Eşit Bölüşüm';
      case 'itemized':
        return 'Herkes Kendi Eklediğini Öder';
      case 'single':
        return 'Tek Kişi Öder';
      default:
        return 'Belirtilmedi';
    }
  };

  // Filter carts
  const uniqueStores = Array.from(new Set(carts.map((c) => c.storeId).filter(Boolean)));

  const filteredCarts = carts.filter((c) => {
    const matchesStatus = statusFilter === 'all' || c.status === statusFilter;
    const matchesStore = storeFilter === 'all' || c.storeId === storeFilter;
    if (!matchesStatus || !matchesStore) return false;

    const q = searchQuery.trim().toLowerCase();
    if (!q) return true;

    const memberNames = (c.members || []).map((member) => member.name || '').join(' ');
    const haystack = [c.code, c.creatorName, c.storeId, c.id, memberNames]
      .filter(Boolean)
      .join(' ')
      .toLowerCase();
    return haystack.includes(q);
  });

  if (loading) {
    return (
      <div style={{ display: 'flex', flexGrow: 1, alignItems: 'center', justifyContent: 'center' }}>
        <div style={{ width: '40px', height: '40px', border: '4px solid var(--border-color)', borderTopColor: 'var(--primary)', borderRadius: '50%', animation: 'spin 1s linear infinite' }}></div>
      </div>
    );
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      
      {/* Header section */}
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '16px' }}>
        <div>
          <h2 style={{ fontSize: '15px', fontWeight: 600, margin: 0, letterSpacing: '-0.01em' }}>Canlı Grup Alışverişi İzleyicisi</h2>
          <p style={{ fontSize: '12.5px', color: 'var(--text-muted)', marginTop: '2px' }}>
            Paylaşımlı sepetleri canlı izleyin, kilit durumunu yönetin ve gerektiğinde müdahale edin.
          </p>
        </div>

        {/* Filters */}
        <div style={{ display: 'flex', gap: '10px', alignItems: 'center', flexWrap: 'wrap' }}>
          <div className="search-input-wrapper" style={{ minWidth: '230px' }}>
            <Search size={18} className="search-icon-inside" />
            <input
              type="text"
              className="search-input"
              placeholder="Grup kodu, kurucu veya üye ile ara..."
              value={searchQuery}
              onChange={(event) => setSearchQuery(event.target.value)}
            />
          </div>
          <select
            className="form-input"
            style={{ padding: '6px 12px', fontSize: '13px', minWidth: '130px' }}
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value)}
          >
            <option value="all">Tüm Durumlar</option>
            <option value="active">Alışveriş Sürüyor</option>
            <option value="checking_out">Ödeme Aşamasında</option>
            <option value="completed">Tamamlananlar</option>
            <option value="cancelled">İptal Edilenler</option>
          </select>

          <select
            className="form-input"
            style={{ padding: '6px 12px', fontSize: '13px', minWidth: '130px' }}
            value={storeFilter}
            onChange={(e) => setStoreFilter(e.target.value)}
          >
            <option value="all">Tüm Şubeler</option>
            {uniqueStores.map((st) => (
              <option key={st} value={st}>{st}</option>
            ))}
          </select>
        </div>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: filteredCarts.length > 0 && selectedCart ? '1fr 380px' : '1fr', gap: '20px', alignItems: 'start' }}>
        
        {/* Left pane: Carts table */}
        <div className="card" style={{ padding: 0, overflow: 'hidden' }}>
          <div style={{ padding: '20px', borderBottom: '1px solid var(--border-color)', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <h3 style={{ fontSize: '14px', fontWeight: '700', margin: 0 }}>
              Gruplar ({filteredCarts.length} sepet bulundu)
            </h3>
          </div>
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ paddingLeft: '24px' }}>Grup Kodu</th>
                <th>Kurucu Üye</th>
                <th>Şube</th>
                <th>Üyeler</th>
                <th>Kilit Durumu</th>
                <th>Durum</th>
                <th>Bölüşme Tipi</th>
                <th style={{ paddingRight: '24px', textAlign: 'right' }}>İşlemler</th>
              </tr>
            </thead>
            <tbody>
              {filteredCarts.map((c) => {
                const isLocked = c.isLocked || c.status === 'checking_out' || c.status === 'completed';
                return (
                  <tr key={c.id} style={{ cursor: 'pointer', backgroundColor: selectedCart?.id === c.id ? 'var(--bg-accent)' : '' }} onClick={() => setSelectedCart(c)}>
                    <td style={{ paddingLeft: '24px' }}>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                        <ShoppingCart size={16} color="var(--primary)" />
                        <span style={{ fontWeight: '800', color: 'var(--primary)' }}>{c.code || 'KODSUZ'}</span>
                      </div>
                    </td>
                    <td>{c.creatorName || 'Bilinmeyen Kurucu'}</td>
                    <td>{c.storeId || 'Bilinmiyor'}</td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                        <Users size={14} color="var(--text-muted)" />
                        <span>{(c.members || []).length} Üye</span>
                      </div>
                    </td>
                    <td>
                      {isLocked ? (
                        <span className="badge badge-danger">
                          <Lock size={12} /> Kilitli
                        </span>
                      ) : (
                        <span className="badge badge-success">
                          <Unlock size={12} /> Açık
                        </span>
                      )}
                    </td>
                    <td>
                      <span className={`badge ${getStatusBadgeClass(c.status)}`}>
                        {getStatusText(c.status)}
                      </span>
                    </td>
                    <td>
                      <span style={{ fontSize: '12px', fontWeight: '500' }}>
                        {getSplitTypeText(c.splitType)}
                      </span>
                    </td>
                    <td style={{ paddingRight: '24px', textAlign: 'right' }}>
                      <button className="btn btn-secondary btn-icon" onClick={(e) => { e.stopPropagation(); setSelectedCart(c); }}>
                        İncele
                      </button>
                    </td>
                  </tr>
                );
              })}
              {filteredCarts.length === 0 && (
                <tr>
                  <td colSpan="8">
                    <EmptyState
                      icon={ShoppingCart}
                      title={
                        statusFilter !== 'all' || storeFilter !== 'all' || searchQuery
                          ? 'Filtrelerle eşleşen grup sepeti yok'
                          : 'Henüz grup alışverişi başlatılmadı'
                      }
                      description={
                        statusFilter !== 'all' || storeFilter !== 'all' || searchQuery
                          ? 'Durum, şube veya arama filtresini değiştirerek tekrar deneyin.'
                          : 'Müşteriler ortak sepet oluşturduğunda canlı oturumlar burada listelenir.'
                      }
                      compact
                    />
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>

        {/* Right pane: Selected cart details & moderation drawer */}
        {selectedCart && (
          <div className="card" style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', borderBottom: '1px solid var(--border-color)', paddingBottom: '16px' }}>
              <h3 style={{ fontSize: '14px', fontWeight: 600, margin: 0 }}>Grup Sepet Detayı: {selectedCart.code}</h3>
              <button className="btn btn-secondary" style={{ height: '30px', padding: '0 10px', fontSize: '12px' }} onClick={() => setSelectedCart(null)}>Kapat</button>
            </div>

            {/* Moderation Controls */}
            <div style={{ backgroundColor: 'var(--bg-accent)', padding: '12px', borderRadius: 'var(--radius-sm)', border: '1px solid var(--border-color)' }}>
              <label className="form-label" style={{ fontSize: '11px', color: 'var(--text-muted)', textTransform: 'uppercase', marginBottom: '8px', display: 'block' }}>
                Moderatör Müdahalesi
              </label>
              <div style={{ display: 'flex', gap: '8px' }}>
                <button
                  className={`btn ${selectedCart.isLocked ? 'btn-secondary' : 'btn-warning'}`}
                  style={{ flex: 1, display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '6px' }}
                  onClick={() => handleToggleLock(selectedCart)}
                >
                  {selectedCart.isLocked ? <><Unlock size={14} /> Kilidi Aç</> : <><Lock size={14} /> Sepeti Kilitle</>}
                </button>

                {selectedCart.status !== 'cancelled' && selectedCart.status !== 'completed' && (
                  <button
                    className="btn btn-danger"
                    style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '6px' }}
                    onClick={() => handleCancelCart(selectedCart)}
                    title="Şüpheli veya terk edilmiş sepeti sonlandır"
                  >
                    <ShieldAlert size={14} /> Feshet
                  </button>
                )}
              </div>
            </div>

            <div>
              <label className="form-label" style={{ fontSize: '11px', color: 'var(--text-muted)', textTransform: 'uppercase' }}>Grup Bilgileri</label>
              <div style={{ display: 'flex', flexDirection: 'column', gap: '8px', marginTop: '6px', fontSize: '13px' }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}><Store size={14} color="var(--text-muted)" /> <strong>Şube:</strong> {selectedCart.storeId}</div>
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}><Users size={14} color="var(--text-muted)" /> <strong>Üyeler:</strong> {(selectedCart.members || []).map(m => m.name).join(', ')}</div>
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}><CreditCard size={14} color="var(--text-muted)" /> <strong>Bölüşme Tipi:</strong> {getSplitTypeText(selectedCart.splitType)}</div>
              </div>
            </div>

            <div>
              <label className="form-label" style={{ fontSize: '11px', color: 'var(--text-muted)', textTransform: 'uppercase' }}>Sepet İçeriği ({(selectedCart.items || []).length} Farklı Ürün)</label>
              <div style={{ display: 'flex', flexDirection: 'column', gap: '10px', marginTop: '8px', maxHeight: '200px', overflowY: 'auto', paddingRight: '4px' }}>
                {(selectedCart.items || []).map((item, idx) => (
                  <div key={idx} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', padding: '10px', backgroundColor: 'var(--bg-accent)', borderRadius: '8px', fontSize: '12px' }}>
                    <div style={{ display: 'flex', flexDirection: 'column' }}>
                      <span style={{ fontWeight: 600 }}>{item.product?.turkishName || item.product?.name}</span>
                      <span style={{ fontSize: '10px', color: 'var(--text-muted)' }}>Ekleyen: {item.addedByName || 'Kurucu'}</span>
                    </div>
                    <span style={{ fontWeight: 600, color: 'var(--primary)' }}>{item.quantity} Adet</span>
                  </div>
                ))}
                {(selectedCart.items || []).length === 0 && (
                  <span style={{ fontSize: '12px', color: 'var(--text-muted)', fontStyle: 'italic' }}>Sepet henüz boş.</span>
                )}
              </div>
            </div>

            {selectedCart.status === 'checking_out' && (
              <div style={{ borderTop: '1px solid var(--border-color)', paddingTop: '16px' }}>
                <label className="form-label" style={{ fontSize: '11px', color: 'var(--text-muted)', textTransform: 'uppercase', marginBottom: '8px', display: 'block' }}>Grup Ödeme Durumları</label>
                <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
                  {Object.entries(selectedCart.payments || {}).map(([uid, info]) => {
                    const memberName = (selectedCart.members || []).find(m => m.uid === uid)?.name || 'Bilinmeyen Üye';
                    const isPaid = info.status === 'paid';
                    return (
                      <div key={uid} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: '12px' }}>
                        <span>{memberName} ({Number(info.amount || 0).toFixed(2)} TL)</span>
                        <span style={{ fontWeight: 600, color: isPaid ? 'var(--success)' : 'var(--warning)' }}>
                          {isPaid ? 'Ödedi ✅' : 'Bekliyor ⏳'}
                        </span>
                      </div>
                    );
                  })}
                </div>
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  );
}
