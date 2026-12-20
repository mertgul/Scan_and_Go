import React, { useState, useEffect } from 'react';
import { collection, onSnapshot, query, orderBy, limit, doc, updateDoc } from 'firebase/firestore';
import { db } from '../firebase';
import { logAdminAction } from '../services/adminService';
import { Search, Eye, Calendar, Tag, CreditCard, X, AlertTriangle, Receipt } from 'lucide-react';
import EmptyState from './common/EmptyState';

function formatReceiptDate(value, options) {
  if (!value) return '-';
  const dateObj = typeof value?.toDate === 'function' ? value.toDate() : new Date(value);
  if (Number.isNaN(dateObj.getTime())) return '-';
  return dateObj.toLocaleString('tr-TR', options);
}

export default function Transactions({ userRole, selectedStoreId }) {
  const [receipts, setReceipts] = useState([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState('');
  const [selectedReceipt, setSelectedReceipt] = useState(null);
  const isStaff = userRole === 'staff';

  const handleAuditAction = async (receiptId, status) => {
    if (isStaff) return;
    if (!window.confirm(`Bu sepet denetimini "${status === 'approved' ? 'ONAYLAMAK' : 'REDDETMEK'}" istediğinize emin misiniz?`)) {
      return;
    }
    try {
      const docRef = doc(db, 'receipts', receiptId);
      await updateDoc(docRef, {
        auditStatus: status
      });
      await logAdminAction({
        action: 'RECEIPT_AUDIT_UPDATED',
        targetId: receiptId,
        details: { auditStatus: status, storeId: selectedStoreId || 'all' },
      });
      setSelectedReceipt(prev => prev ? { ...prev, auditStatus: status } : null);
    } catch (err) {
      console.error("Error updating audit status:", err);
      alert("Denetim güncellenirken hata oluştu: " + err.message);
    }
  };

  useEffect(() => {
    const q = query(collection(db, 'receipts'), orderBy('date', 'desc'), limit(250));
    const unsubscribe = onSnapshot(q, (snapshot) => {
      const list = [];
      snapshot.forEach((doc) => {
        list.push(doc.data());
      });
      setReceipts(list);
      setLoading(false);
    }, (error) => {
      console.error("Error reading receipts:", error);
      setLoading(false);
    });

    return () => unsubscribe();
  }, []);

  const filteredReceipts = receipts.filter((r) => {
    const matchesStore = !selectedStoreId || r.storeId === selectedStoreId;
    if (!matchesStore) return false;

    const q = searchQuery.toLowerCase();
    return (
      (r.id || '').toLowerCase().includes(q) ||
      (r.userId || '').toLowerCase().includes(q) ||
      (r.paymentMethod || '').toLowerCase().includes(q)
    );
  });

  if (loading) {
    return (
      <div style={{ display: 'flex', flexGrow: 1, alignItems: 'center', justifyContent: 'center' }}>
        <div style={{ width: '40px', height: '40px', border: '4px solid var(--border-color)', borderTopColor: 'var(--primary)', borderRadius: '50%', animation: 'spin 1s linear infinite' }}></div>
      </div>
    );
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
      
      {/* Header / Search Filters */}
      <div className="card filters-bar">
        <div className="search-input-wrapper" style={{ maxWidth: '450px' }}>
          <Search size={18} className="search-icon-inside" />
          <input
            type="text"
            className="search-input"
            placeholder="İşlem Kodu (Fiş No) veya Kullanıcı ID ile arayın..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
          />
        </div>
      </div>

      {/* Receipts Table */}
      <div className="card" style={{ padding: '0px' }}>
        <div className="table-container">
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ paddingLeft: '24px' }}>Fiş Numarası</th>
                <th>Tarih & Saat</th>
                <th>Kullanıcı ID</th>
                <th>Ödeme Şekli</th>
                <th>Tutar</th>
                <th>İndirim</th>
                <th>Denetim Durumu</th>
                <th style={{ paddingRight: '24px', textAlign: 'right' }}>Görüntüle</th>
              </tr>
            </thead>
            <tbody>
              {filteredReceipts.map((r) => {
                const dateStr = formatReceiptDate(r.date, {
                  day: 'numeric',
                  month: 'long',
                  year: 'numeric',
                  hour: '2-digit',
                  minute: '2-digit'
                });
                const totalAmount = Number(r.totalAmount || 0);
                const savingsAmount = Number(r.savings || 0);
                return (
                  <tr key={r.id}>
                    <td style={{ paddingLeft: '24px', fontFamily: 'var(--font-mono)', fontWeight: 'bold' }}>{r.id}</td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                        <Calendar size={14} style={{ color: 'var(--text-muted)' }} />
                        <span>{dateStr}</span>
                      </div>
                    </td>
                    <td style={{ fontSize: '12px', color: 'var(--text-secondary)', maxWidth: '140px', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                      {r.userId || 'Misafir Kullanıcı'}
                    </td>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                        <CreditCard size={14} style={{ color: 'var(--primary)' }} />
                        <span style={{ fontWeight: '600' }}>
                          {r.paymentMethod === 'Credit Card' ? 'Kredi Kartı' : (r.paymentMethod === 'Wallet' || r.paymentMethod === 'Cüzdan' ? 'Cüzdan' : r.paymentMethod)}
                        </span>
                      </div>
                    </td>
                    <td style={{ fontWeight: '800', color: 'var(--text-primary)' }}>{totalAmount.toFixed(2)} TL</td>
                    <td style={{ color: 'var(--danger)', fontWeight: '600' }}>
                      {savingsAmount > 0 ? (
                        <div style={{ display: 'flex', alignItems: 'center', gap: '4px' }}>
                          <Tag size={12} />
                          <span>-{savingsAmount.toFixed(2)} TL</span>
                        </div>
                      ) : (
                        '-'
                      )}
                    </td>
                    <td>
                      <span className={`badge ${
                        r.auditStatus === 'approved' ? 'badge-success' : (r.auditStatus === 'rejected' ? 'badge-danger' : (r.auditStatus === 'pending' ? 'badge-warning' : 'badge-secondary'))
                      }`} style={{ opacity: r.auditStatus === 'none' ? 0.6 : 1 }}>
                        {r.auditStatus === 'approved' ? 'Denetim: Geçti' : (r.auditStatus === 'rejected' ? 'Denetim: Kaldı' : (r.auditStatus === 'pending' ? 'Denetim Bekliyor' : 'Rastgele Geçiş'))}
                      </span>
                    </td>
                    <td style={{ paddingRight: '24px', textAlign: 'right' }}>
                      <button className="btn btn-secondary btn-icon" onClick={() => setSelectedReceipt(r)} title="Fiş Detayı">
                        <Eye size={16} />
                      </button>
                    </td>
                  </tr>
                );
              })}
              {filteredReceipts.length === 0 && (
                <tr>
                  <td colSpan="8">
                    <EmptyState
                      icon={Receipt}
                      title={searchQuery ? 'Aramanızla eşleşen fiş yok' : 'Hiç alışveriş fişi bulunamadı'}
                      description={
                        searchQuery
                          ? `"${searchQuery}" için fiş numarası, kullanıcı veya ödeme yöntemi eşleşmesi yok.`
                          : 'Seçili şubede tamamlanmış bir satış işlemi henüz bulunmuyor.'
                      }
                      compact
                    />
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Receipt Details Modal */}
      {selectedReceipt && (
        <div className="modal-overlay">
          <div className="modal-content" style={{ maxWidth: '420px' }}>
            <div className="modal-header">
              <h3 className="modal-title">Fiş Detayı</h3>
              <button
                type="button"
                className="modal-close-btn"
                onClick={() => setSelectedReceipt(null)}
                data-modal-close
                aria-label="Kapat"
              >
                <X size={20} />
              </button>
            </div>
            <div className="modal-body">
              <div className="receipt-paper">
                <div style={{ textAlign: 'center', marginBottom: '14px' }}>
                  <h4 style={{ fontSize: '14px', fontWeight: 600, textTransform: 'uppercase', letterSpacing: '1px' }}>SCAN & GO MARKET</h4>
                  <p style={{ fontSize: '11px', color: 'var(--text-secondary)' }}>Masaüstü Dijital Satış Fişi</p>
                </div>
                
                <div style={{ display: 'flex', flexDirection: 'column', gap: '4px', fontSize: '11px', color: 'var(--text-secondary)' }}>
                  <div><strong>FİŞ NO:</strong> {selectedReceipt.id}</div>
                  <div><strong>TARİH:</strong> {formatReceiptDate(selectedReceipt.date)}</div>
                  <div><strong>ÖDEME YÖNTEMİ:</strong> {selectedReceipt.paymentMethod === 'Credit Card' ? 'Kredi Kartı' : (selectedReceipt.paymentMethod === 'Wallet' || selectedReceipt.paymentMethod === 'Cüzdan' ? 'Cüzdan' : selectedReceipt.paymentMethod)}</div>
                  <div><strong>DENETİM DURUMU:</strong> {selectedReceipt.auditStatus === 'approved' ? 'Denetimden Geçti (Onaylandı)' : (selectedReceipt.auditStatus === 'rejected' ? 'Uyuşmazlık Var (Kaldı)' : (selectedReceipt.auditStatus === 'pending' ? 'Denetim Bekliyor' : 'Rastgele Denetim Gerekmedi'))}</div>
                  {selectedReceipt.userId && (
                    <div style={{ overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}><strong>KULLANICI:</strong> {selectedReceipt.userId}</div>
                  )}
                </div>

                <div className="receipt-divider"></div>

                {/* Items */}
                <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
                  {selectedReceipt.items && selectedReceipt.items.map((item, idx) => {
                    const price = Number(item.product?.discountPrice || item.product?.price || 0);
                    const qty = Number(item.quantity || 0);
                    return (
                      <div key={idx} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start' }}>
                        <div>
                          <div style={{ fontWeight: 600 }}>{item.product?.turkishName || item.product?.name}</div>
                          <div style={{ fontSize: '11px', color: 'var(--text-secondary)' }}>{qty} adet x {price.toFixed(2)} TL</div>
                        </div>
                        <div style={{ fontWeight: 600 }}>{(price * qty).toFixed(2)} TL</div>
                      </div>
                    );
                  })}
                </div>

                <div className="receipt-divider"></div>

                {/* Totals */}
                <div style={{ display: 'flex', flexDirection: 'column', gap: '4px', fontSize: '12px' }}>
                  <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                    <span>Ara Toplam:</span>
                    <span>{Number(selectedReceipt.subtotal || 0).toFixed(2)} TL</span>
                  </div>
                  {Number(selectedReceipt.savings || 0) > 0 && (
                    <div style={{ display: 'flex', justifyContent: 'space-between', color: 'var(--danger)', fontWeight: 600 }}>
                      <span>Kupon/İndirim:</span>
                      <span>-{Number(selectedReceipt.savings || 0).toFixed(2)} TL</span>
                    </div>
                  )}
                  <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                    <span>KDV (%10):</span>
                    <span>{Number(selectedReceipt.tax || 0).toFixed(2)} TL</span>
                  </div>
                  <div className="receipt-divider" style={{ borderStyle: 'solid', borderColor: 'var(--text-muted)' }}></div>
                  <div style={{ display: 'flex', justifyContent: 'space-between', fontWeight: 600, fontSize: '14px' }}>
                    <span>GENEL TOPLAM:</span>
                    <span>{Number(selectedReceipt.totalAmount || 0).toFixed(2)} TL</span>
                  </div>
                </div>

                <div className="receipt-divider"></div>

                <div style={{ textAlign: 'center', fontSize: '11px', color: 'var(--text-secondary)', marginTop: '8px' }}>
                  <div>Bizi tercih ettiğiniz için teşekkür ederiz!</div>
                  <div style={{ fontFamily: 'var(--font-mono)', fontSize: '9px', marginTop: '10px', wordBreak: 'break-all' }}>{selectedReceipt.qrData}</div>
                </div>
              </div>

              {selectedReceipt.auditStatus === 'pending' && (
                <div style={{ 
                  marginTop: '16px', 
                  padding: '16px', 
                  backgroundColor: 'var(--warning-light)', 
                  borderRadius: 'var(--radius-sm)', 
                  border: '1px solid var(--warning)',
                  display: 'flex',
                  flexDirection: 'column',
                  gap: '12px'
                }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: '8px', color: '#d97706', fontWeight: 'bold', fontSize: '14px' }}>
                    <AlertTriangle size={18} />
                    <span>Sepet Güvenlik Denetimi Bekliyor</span>
                  </div>
                  <p style={{ fontSize: '12px', color: 'var(--text-secondary)', margin: 0, lineHeight: '1.4' }}>
                    Bu alışveriş şüpheli aktivite veya yaş sınırı/güvenlik etiketli ürün barındırdığı için incelemeye alınmıştır. Lütfen sepeti fiziksel olarak doğrulayın.
                  </p>
                  <div style={{ display: 'flex', gap: '10px' }}>
                    <button 
                      type="button"
                      className="btn btn-danger" 
                      onClick={() => handleAuditAction(selectedReceipt.id, 'rejected')}
                      disabled={isStaff}
                      title={isStaff ? 'Personel denetim kararını değiştiremez' : 'Uyuşmazlık Bildir'}
                      style={{ flex: 1 }}
                    >
                      Uyuşmazlık Bildir (Red)
                    </button>
                    <button 
                      type="button"
                      className="btn btn-primary" 
                      onClick={() => handleAuditAction(selectedReceipt.id, 'approved')}
                      disabled={isStaff}
                      title={isStaff ? 'Personel denetim kararını değiştiremez' : 'Doğrulamayı Onayla'}
                      style={{ flex: 1 }}
                    >
                      Doğrulamayı Onayla
                    </button>
                  </div>
                </div>
              )}
            </div>
            <div className="modal-footer">
              <button className="btn btn-secondary" onClick={() => setSelectedReceipt(null)} style={{ width: '100%' }}>
                Kapat
              </button>
            </div>
          </div>
        </div>
      )}

    </div>
  );
}
