import React, { useState, useEffect } from 'react';
import {
  collection,
  onSnapshot,
  query,
  orderBy,
  limit,
  doc,
  updateDoc,
  deleteDoc,
} from 'firebase/firestore';
import { db } from '../firebase';
import { Users, ListChecks, CheckCircle2, Circle, Trash2, Search } from 'lucide-react';
import EmptyState from './common/EmptyState';

/**
 * Ortak alışveriş listeleri (shared_lists) canlı izleme ekranı.
 * Sepet/ödeme akışından bağımsızdır; yalnızca üye ve ürün durumunu gösterir.
 */
export default function SharedLists() {
  const [lists, setLists] = useState([]);
  const [productNames, setProductNames] = useState({});
  const [loading, setLoading] = useState(true);
  const [selectedList, setSelectedList] = useState(null);
  const [statusFilter, setStatusFilter] = useState('all');
  const [searchQuery, setSearchQuery] = useState('');

  useEffect(() => {
    const q = query(collection(db, 'shared_lists'), orderBy('createdAt', 'desc'), limit(200));
    const unsub = onSnapshot(
      q,
      (snapshot) => {
        const data = [];
        snapshot.forEach((docSnap) => {
          data.push({ id: docSnap.id, ...docSnap.data() });
        });
        setLists(data);
        setLoading(false);
      },
      (err) => {
        console.error('Error loading shared lists:', err);
        setLoading(false);
      }
    );

    return () => unsub();
  }, []);

  useEffect(() => {
    const unsub = onSnapshot(collection(db, 'products'), (snapshot) => {
      const map = {};
      snapshot.forEach((docSnap) => {
        const product = docSnap.data();
        map[product.barcode] = product.turkishName || product.name || product.barcode;
      });
      setProductNames(map);
    });
    return () => unsub();
  }, []);

  const handleComplete = async (list) => {
    if (!window.confirm(`"${list.code}" kodlu ortak listeyi tamamlandı olarak işaretlemek istiyor musunuz?`)) {
      return;
    }
    try {
      await updateDoc(doc(db, 'shared_lists', list.id), {
        status: 'completed',
        updatedAt: new Date(),
      });
      setSelectedList((prev) => (prev && prev.id === list.id ? { ...prev, status: 'completed' } : prev));
    } catch (err) {
      console.error('Error completing shared list:', err);
      alert('Liste güncellenemedi: ' + err.message);
    }
  };

  const handleDelete = async (list) => {
    if (!window.confirm(`"${list.code}" kodlu ortak listeyi kalıcı olarak silmek istediğinize emin misiniz?`)) {
      return;
    }
    try {
      await deleteDoc(doc(db, 'shared_lists', list.id));
      setSelectedList(null);
    } catch (err) {
      console.error('Error deleting shared list:', err);
      alert('Liste silinemedi: ' + err.message);
    }
  };

  const getStatusBadgeClass = (status) => {
    if (status === 'completed') return 'badge-success';
    if (status === 'active') return 'badge-warning';
    return 'badge-secondary';
  };

  const getStatusText = (status) => {
    if (status === 'completed') return 'Tamamlandı';
    if (status === 'active') return 'Aktif';
    return 'Bilinmiyor';
  };

  const getProductName = (barcode) => productNames[barcode] || barcode;

  // Arama; liste kodu, kurucu, üye adları ve ürün adı/barkodları üzerinde çalışır.
  const filteredLists = lists.filter((list) => {
    if (statusFilter !== 'all' && list.status !== statusFilter) return false;

    const q = searchQuery.trim().toLowerCase();
    if (!q) return true;

    const memberNames = (list.members || [])
      .map((member) => member.name || '')
      .join(' ');
    const itemNames = (list.items || [])
      .map((item) => `${item.barcode || ''} ${getProductName(item.barcode)}`)
      .join(' ');
    const haystack = [list.code, list.creatorName, list.id, memberNames, itemNames]
      .filter(Boolean)
      .join(' ')
      .toLowerCase();

    return haystack.includes(q);
  });

  if (loading) {
    return (
      <div style={{ display: 'flex', flexGrow: 1, alignItems: 'center', justifyContent: 'center' }}>
        <div
          style={{
            width: '40px',
            height: '40px',
            border: '4px solid var(--border-color)',
            borderTopColor: 'var(--primary)',
            borderRadius: '50%',
            animation: 'spin 1s linear infinite',
          }}
        />
      </div>
    );
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '16px' }}>
        <div>
          <h2 style={{ fontSize: '15px', fontWeight: 600, margin: 0, letterSpacing: '-0.01em' }}>
            Ortak Liste İzleyicisi
          </h2>
          <p style={{ fontSize: '12.5px', color: 'var(--text-muted)', marginTop: '2px' }}>
            Gerçek zamanlı ortak alışveriş listelerini, üyeleri ve işaretlenen ürünleri izleyin.
          </p>
        </div>

        <div style={{ display: 'flex', gap: '10px', alignItems: 'center', flexWrap: 'wrap' }}>
          <div className="search-input-wrapper" style={{ minWidth: '250px' }}>
            <Search size={18} className="search-icon-inside" />
            <input
              type="text"
              className="search-input"
              placeholder="Liste kodu, kurucu, üye veya ürün ile ara..."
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
            <option value="active">Aktif</option>
            <option value="completed">Tamamlananlar</option>
          </select>
        </div>
      </div>

      <div
        style={{
          display: 'grid',
          gridTemplateColumns: filteredLists.length > 0 && selectedList ? '1fr 380px' : '1fr',
          gap: '20px',
          alignItems: 'start',
        }}
      >
        <div className="card" style={{ padding: 0, overflow: 'hidden' }}>
          <div
            style={{
              padding: '20px',
              borderBottom: '1px solid var(--border-color)',
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'center',
            }}
          >
            <h3 style={{ fontSize: '14px', fontWeight: '700', margin: 0 }}>
              Listeler ({filteredLists.length} liste bulundu)
            </h3>
          </div>
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ paddingLeft: '24px' }}>Liste Kodu</th>
                <th>Kurucu</th>
                <th>Üyeler</th>
                <th>Ürün</th>
                <th>İlerleme</th>
                <th>Durum</th>
                <th style={{ paddingRight: '24px', textAlign: 'right' }}>İşlemler</th>
              </tr>
            </thead>
            <tbody>
              {filteredLists.map((list) => {
                const items = list.items || [];
                const checked = items.filter((item) => item.isChecked).length;
                return (
                  <tr
                    key={list.id}
                    style={{
                      cursor: 'pointer',
                      backgroundColor: selectedList?.id === list.id ? 'var(--bg-accent)' : '',
                    }}
                    onClick={() => setSelectedList(list)}
                  >
                    <td style={{ paddingLeft: '24px' }}>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                        <ListChecks size={16} color="var(--primary)" />
                        <span style={{ fontWeight: '800', color: 'var(--primary)' }}>
                          {list.code || 'KODSUZ'}
                        </span>
                      </div>
                    </td>
                    <td>{list.creatorName || 'Bilinmeyen Kurucu'}</td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                        <Users size={14} color="var(--text-muted)" />
                        <span>{(list.members || []).length} Üye</span>
                      </div>
                    </td>
                    <td>{items.length} Ürün</td>
                    <td>
                      <span style={{ fontSize: '12px', fontWeight: '500' }}>
                        {checked} / {items.length}
                      </span>
                    </td>
                    <td>
                      <span className={`badge ${getStatusBadgeClass(list.status)}`}>
                        {getStatusText(list.status)}
                      </span>
                    </td>
                    <td style={{ paddingRight: '24px', textAlign: 'right' }}>
                      <button
                        className="btn btn-secondary btn-icon"
                        onClick={(e) => {
                          e.stopPropagation();
                          setSelectedList(list);
                        }}
                      >
                        İncele
                      </button>
                    </td>
                  </tr>
                );
              })}
              {filteredLists.length === 0 && (
                <tr>
                  <td colSpan="7">
                    <EmptyState
                      icon={ListChecks}
                      title={
                        statusFilter !== 'all' || searchQuery
                          ? 'Filtrelerle eşleşen ortak liste yok'
                          : 'Henüz ortak liste oluşturulmadı'
                      }
                      description={
                        statusFilter !== 'all' || searchQuery
                          ? 'Durum filtresini veya arama sorgusunu değiştirerek tekrar deneyin.'
                          : 'Müşteriler ortak alışveriş listesi paylaştığında burada canlı olarak görünür.'
                      }
                      compact
                    />
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>

        {selectedList && (
          <div className="card" style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
            <div
              style={{
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                borderBottom: '1px solid var(--border-color)',
                paddingBottom: '16px',
              }}
            >
              <h3 style={{ fontSize: '14px', fontWeight: 600, margin: 0 }}>
                Liste Detayı: {selectedList.code}
              </h3>
              <button
                className="btn btn-secondary"
                style={{ height: '30px', padding: '0 10px', fontSize: '12px' }}
                onClick={() => setSelectedList(null)}
              >
                Kapat
              </button>
            </div>

            <div>
              <label
                className="form-label"
                style={{ fontSize: '11px', color: 'var(--text-muted)', textTransform: 'uppercase' }}
              >
                Liste Bilgileri
              </label>
              <div style={{ display: 'flex', flexDirection: 'column', gap: '8px', marginTop: '6px', fontSize: '13px' }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <Users size={14} color="var(--text-muted)" />
                  <strong>Üyeler:</strong>{' '}
                  {(selectedList.members || []).map((member) => member.name).join(', ') || '-'}
                </div>
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <ListChecks size={14} color="var(--text-muted)" />
                  <strong>Durum:</strong> {getStatusText(selectedList.status)}
                </div>
              </div>
            </div>

            <div>
              <label
                className="form-label"
                style={{ fontSize: '11px', color: 'var(--text-muted)', textTransform: 'uppercase' }}
              >
                Liste İçeriği ({(selectedList.items || []).length} Ürün)
              </label>
              <div
                style={{
                  display: 'flex',
                  flexDirection: 'column',
                  gap: '10px',
                  marginTop: '8px',
                  maxHeight: '260px',
                  overflowY: 'auto',
                  paddingRight: '4px',
                }}
              >
                {(selectedList.items || []).map((item, idx) => (
                  <div
                    key={`${item.barcode}-${idx}`}
                    style={{
                      display: 'flex',
                      justifyContent: 'space-between',
                      alignItems: 'center',
                      padding: '10px',
                      backgroundColor: 'var(--bg-accent)',
                      borderRadius: '8px',
                      fontSize: '12px',
                    }}
                  >
                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                      {item.isChecked ? (
                        <CheckCircle2 size={15} color="var(--success)" />
                      ) : (
                        <Circle size={15} color="var(--text-muted)" />
                      )}
                      <div style={{ display: 'flex', flexDirection: 'column' }}>
                        <span style={{ fontWeight: 600 }}>{getProductName(item.barcode)}</span>
                        <span style={{ fontSize: '10px', color: 'var(--text-muted)' }}>
                          {item.updatedByName ? `Güncelleyen: ${item.updatedByName}` : item.barcode}
                        </span>
                      </div>
                    </div>
                    <span style={{ fontWeight: 600, color: 'var(--primary)' }}>{item.quantity} Adet</span>
                  </div>
                ))}
                {(selectedList.items || []).length === 0 && (
                  <span style={{ fontSize: '12px', color: 'var(--text-muted)', fontStyle: 'italic' }}>
                    Liste henüz boş.
                  </span>
                )}
              </div>
            </div>

            <div style={{ display: 'flex', gap: '8px', borderTop: '1px solid var(--border-color)', paddingTop: '16px' }}>
              {selectedList.status !== 'completed' && (
                <button
                  className="btn btn-warning"
                  style={{ flex: 1 }}
                  onClick={() => handleComplete(selectedList)} 
                >
                  Tamamlandı İşaretle
                </button>
              )}
              <button
                className="btn btn-danger"
                style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '6px' }}
                onClick={() => handleDelete(selectedList)}
              >
                <Trash2 size={14} /> Sil
              </button>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
