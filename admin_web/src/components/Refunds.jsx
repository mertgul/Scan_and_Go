import React, { useState, useEffect } from 'react';
import { collection, onSnapshot, query, orderBy, limit } from 'firebase/firestore';
import { db } from '../firebase';
import { processRefundAction } from '../services/adminService';
import { Search, Check, X, DollarSign, AlertCircle, RotateCcw } from 'lucide-react';
import EmptyState from './common/EmptyState';

export default function Refunds({ userRole }) {
  const [requests, setRequests] = useState([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState('');
  const [statusFilter, setStatusFilter] = useState('all'); // all, pending, approved, rejected
  
  // Modals state
  const [selectedReq, setSelectedReq] = useState(null);
  const [actionType, setActionType] = useState(null); // 'approve' or 'reject'
  const [adminNotes, setAdminNotes] = useState('');
  const [isSubmitting, setIsSubmitting] = useState(false);

  const isStaff = userRole === 'staff';

  useEffect(() => {
    const q = query(collection(db, 'refund_requests'), orderBy('createdAt', 'desc'), limit(250));
    const unsubscribe = onSnapshot(q, (snapshot) => {
      const list = [];
      snapshot.forEach((doc) => {
        list.push({ id: doc.id, ...doc.data() });
      });
      setRequests(list);
      setLoading(false);
    }, (error) => {
      console.error("Error reading refund requests:", error);
      setLoading(false);
    });

    return () => unsubscribe();
  }, []);

  const handleOpenActionModal = (req, type) => {
    setSelectedReq(req);
    setActionType(type);
    setAdminNotes('');
  };

  const handleCloseModal = () => {
    setSelectedReq(null);
    setActionType(null);
    setAdminNotes('');
  };

  const handleSubmitAction = async () => {
    if (!selectedReq || isStaff) return;
    if (actionType === 'reject' && !adminNotes.trim()) {
      alert("Red sebebini açıklamak zorunludur!");
      return;
    }

    setIsSubmitting(true);
    try {
      await processRefundAction({
        requestId: selectedReq.id,
        action: actionType,
        adminNotes: adminNotes.trim(),
        receiptId: selectedReq.receiptId,
        userId: selectedReq.userId,
      });

      handleCloseModal();
    } catch (err) {
      console.error("Error processing refund request action:", err);
      alert("İşlem sırasında hata oluştu: " + err.message);
    } finally {
      setIsSubmitting(false);
    }
  };

  // Filter requests
  const filteredRequests = requests.filter((r) => {
    // Status check
    if (statusFilter !== 'all' && r.status !== statusFilter) return false;

    // Search query check
    const q = searchQuery.toLowerCase();
    return (
      (r.userName || '').toLowerCase().includes(q) ||
      (r.userEmail || '').toLowerCase().includes(q) ||
      (r.receiptId || '').toLowerCase().includes(q) ||
      (r.productNameTR || r.productNameEN || '').toLowerCase().includes(q) ||
      (r.id || '').toLowerCase().includes(q)
    );
  });

  // Calculate statistics
  const pendingCount = requests.filter(r => r.status === 'pending').length;
  const approvedCount = requests.filter(r => r.status === 'approved').length;
  const totalRefundedAmount = requests
    .filter(r => r.status === 'approved')
    .reduce((sum, r) => sum + (r.refundAmount || 0), 0);

  if (loading) {
    return (
      <div style={{ display: 'flex', flexGrow: 1, alignItems: 'center', justifyContent: 'center' }}>
        <div style={{ width: '40px', height: '40px', border: '4px solid var(--border-color)', borderTopColor: 'var(--primary)', borderRadius: '50%', animation: 'spin 1s linear infinite' }}></div>
      </div>
    );
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
      
      {/* Stats Cards */}
      <div className="stats-grid" style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))', gap: '20px' }}>
        <div className="card stat-card">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <div>
              <span className="stat-label">Bekleyen İadeler</span>
              <h3 className="stat-value" style={{ color: 'var(--warning)' }}>{pendingCount}</h3>
            </div>
            <div className="stat-icon-wrapper" style={{ backgroundColor: 'var(--warning-light)', color: 'var(--warning)' }}>
              <AlertCircle size={22} />
            </div>
          </div>
        </div>
        <div className="card stat-card">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <div>
              <span className="stat-label">Onaylanan İadeler</span>
              <h3 className="stat-value" style={{ color: 'var(--success)' }}>{approvedCount}</h3>
            </div>
            <div className="stat-icon-wrapper" style={{ backgroundColor: 'var(--success-light)', color: 'var(--success)' }}>
              <Check size={22} />
            </div>
          </div>
        </div>
        <div className="card stat-card">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <div>
              <span className="stat-label">Toplam İade Edilen</span>
              <h3 className="stat-value" style={{ color: 'var(--primary)' }}>{totalRefundedAmount.toFixed(2)} TL</h3>
            </div>
            <div className="stat-icon-wrapper" style={{ backgroundColor: 'var(--primary-light)', color: 'var(--primary)' }}>
              <DollarSign size={22} />
            </div>
          </div>
        </div>
      </div>

      {/* Filters and search */}
      <div className="card filters-bar" style={{ display: 'flex', flexWrap: 'wrap', gap: '16px', justifyContent: 'space-between', alignItems: 'center' }}>
        {/* Status Tabs */}
        <div style={{ display: 'flex', gap: '8px' }}>
          {[
            { id: 'all', label: 'Tümü' },
            { id: 'pending', label: 'Bekleyenler' },
            { id: 'approved', label: 'Onaylananlar' },
            { id: 'rejected', label: 'Reddedilenler' },
          ].map(tab => (
            <button
              key={tab.id}
              onClick={() => setStatusFilter(tab.id)}
              className={`btn ${statusFilter === tab.id ? 'btn-primary' : 'btn-secondary'}`}
              style={{ padding: '0 16px', borderRadius: 'var(--radius-sm)', fontSize: '13px', fontWeight: 600 }}
            >
              {tab.label}
            </button>
          ))}
        </div>

        {/* Search */}
        <div className="search-input-wrapper" style={{ maxWidth: '380px', flexGrow: 1 }}>
          <Search size={18} className="search-icon-inside" />
          <input
            type="text"
            className="search-input"
            placeholder="Müşteri, e-posta veya fiş no ile ara..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
          />
        </div>
      </div>

      {/* Requests Table */}
      <div className="card" style={{ padding: '0px' }}>
        <div className="table-container">
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ paddingLeft: '24px' }}>Müşteri</th>
                <th>Tarih</th>
                <th>Fiş Numarası</th>
                <th>Talep Edilen Ürün</th>
                <th>İade Nedeni</th>
                <th>İade Tutarı</th>
                <th>Durum</th>
                <th style={{ paddingRight: '24px', textAlign: 'right' }}>İşlemler</th>
              </tr>
            </thead>
            <tbody>
              {filteredRequests.map((r) => {
                const dateObj = typeof r.createdAt?.toDate === 'function'
                  ? r.createdAt.toDate()
                  : (r.createdAt?.seconds ? new Date(r.createdAt.seconds * 1000) : (r.createdAt ? new Date(r.createdAt) : null));
                const dateStr = dateObj && !Number.isNaN(dateObj.getTime())
                  ? dateObj.toLocaleString('tr-TR', {
                      day: 'numeric',
                      month: 'short',
                      year: 'numeric',
                      hour: '2-digit',
                      minute: '2-digit'
                    })
                  : '-';
                return (
                  <tr key={r.id}>
                    <td style={{ paddingLeft: '24px' }}>
                      <div style={{ display: 'flex', flexDirection: 'column' }}>
                        <span style={{ fontWeight: 'bold' }}>{r.userName || 'Kullanıcı'}</span>
                        <span style={{ fontSize: '11px', color: 'var(--text-secondary)' }}>{r.userEmail || ''}</span>
                      </div>
                    </td>
                    <td style={{ fontSize: '12px', whiteSpace: 'nowrap' }}>{dateStr}</td>
                    <td style={{ fontFamily: 'var(--font-mono)', fontWeight: '600', fontSize: '12px' }}>{r.receiptId}</td>
                    <td>
                      <div style={{ display: 'flex', flexDirection: 'column' }}>
                        <span style={{ fontWeight: 'bold' }}>{r.productNameTR || r.productNameEN}</span>
                        <span style={{ fontSize: '11px', color: 'var(--text-secondary)' }}>{r.quantity} adet x {Number(r.productPrice || 0).toFixed(2)} TL</span>
                      </div>
                    </td>
                    <td>
                      <div style={{ display: 'flex', flexDirection: 'column', maxWidth: '200px' }}>
                        <span style={{ fontWeight: '600', fontSize: '13px' }}>{r.reason}</span>
                        {r.reasonDetails && (
                          <span style={{ fontSize: '11px', color: 'var(--text-secondary)', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }} title={r.reasonDetails}>
                            {r.reasonDetails}
                          </span>
                        )}
                      </div>
                    </td>
                    <td style={{ fontWeight: '800', color: 'var(--primary)' }}>{Number(r.refundAmount || 0).toFixed(2)} TL</td>
                    <td>
                      <span className={`badge ${
                        r.status === 'approved' ? 'badge-success' : (r.status === 'rejected' ? 'badge-danger' : 'badge-warning')
                      }`}>
                        {r.status === 'approved' ? 'Onaylandı' : (r.status === 'rejected' ? 'Reddedildi' : 'Beklemede')}
                      </span>
                    </td>
                    <td style={{ paddingRight: '24px', textAlign: 'right' }}>
                      {r.status === 'pending' ? (
                        <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '8px' }}>
                          <button
                            className="btn btn-icon"
                            style={{ backgroundColor: 'var(--danger-light)', color: 'var(--danger)', border: 'none', borderRadius: '10px', padding: '6px' }}
                            onClick={() => handleOpenActionModal(r, 'reject')}
                            title="Reddet"
                            disabled={isStaff}
                          >
                            <X size={16} />
                          </button>
                          <button
                            className="btn btn-icon"
                            style={{ backgroundColor: 'var(--success-light)', color: 'var(--success)', border: 'none', borderRadius: '10px', padding: '6px' }}
                            onClick={() => handleOpenActionModal(r, 'approve')}
                            title="Onayla"
                            disabled={isStaff}
                          >
                            <Check size={16} />
                          </button>
                        </div>
                      ) : (
                        <div style={{ fontSize: '11px', color: 'var(--text-muted)', fontStyle: 'italic', maxWidth: '140px', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }} title={r.adminNotes}>
                          {r.adminNotes || 'Not eklenmedi.'}
                        </div>
                      )}
                    </td>
                  </tr>
                );
              })}
              {filteredRequests.length === 0 && (
                <tr>
                  <td colSpan="8">
                    <EmptyState
                      icon={RotateCcw}
                      title={
                        statusFilter !== 'all' || searchQuery
                          ? 'Filtrelerle eşleşen iade talebi yok'
                          : 'Henüz iade talebi yok'
                      }
                      description={
                        statusFilter !== 'all' || searchQuery
                          ? 'Durum filtresini veya arama sorgusunu değiştirerek tekrar deneyin.'
                          : 'Müşteriler iade başvurusu yaptığında talepler burada görüntülenir.'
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

      {/* Action Modal (Approve or Reject notes) */}
      {selectedReq && (
        <div className="modal-overlay">
          <div className="modal-content" style={{ maxWidth: '400px' }}>
            <div className="modal-header">
              <h3 className="modal-title">
                {actionType === 'approve' ? 'Talebi Onayla' : 'Talebi Reddet'}
              </h3>
              <button
                type="button"
                className="modal-close-btn"
                onClick={handleCloseModal}
                data-modal-close
                aria-label="Kapat"
              >
                <X size={20} />
              </button>
            </div>
            <div className="modal-body" style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
              <div style={{ backgroundColor: 'var(--bg-accent)', padding: '12px', borderRadius: 'var(--radius-sm)', fontSize: '13px' }}>
                <div style={{ display: 'flex', gap: '6px', marginBottom: '4px' }}>
                  <strong>Müşteri:</strong> <span>{selectedReq.userName}</span>
                </div>
                <div style={{ display: 'flex', gap: '6px', marginBottom: '4px' }}>
                  <strong>Ürün:</strong> <span>{selectedReq.productNameTR || selectedReq.productNameEN}</span>
                </div>
                <div style={{ display: 'flex', gap: '6px' }}>
                  <strong>İade Tutarı:</strong> <span style={{ color: 'var(--primary)', fontWeight: 'bold' }}>{Number(selectedReq.refundAmount || 0).toFixed(2)} TL</span>
                </div>
              </div>

              <div>
                <label className="form-label" style={{ display: 'block', marginBottom: '6px' }}>
                  {actionType === 'approve' ? 'Yönetici Notu (İsteğe Bağlı)' : 'Red Nedeni (Zorunlu)'}
                </label>
                <textarea
                  className="form-input"
                  rows="3"
                  placeholder={actionType === 'approve' ? 'Kullanıcıya iletilecek açıklama notu...' : 'Talebin reddedilme nedenini açıklayın...'}
                  value={adminNotes}
                  onChange={(e) => setAdminNotes(e.target.value)}
                  style={{ width: '100%', fontFamily: 'inherit' }}
                />
              </div>
            </div>
            <div className="modal-footer" style={{ display: 'flex', gap: '10px' }}>
              <button className="btn btn-secondary" style={{ flexGrow: 1 }} onClick={handleCloseModal} disabled={isSubmitting}>
                İptal
              </button>
              <button
                className={`btn ${actionType === 'approve' ? 'btn-primary' : 'btn-danger'}`}
                style={{ flexGrow: 1 }}
                onClick={handleSubmitAction}
                disabled={isSubmitting}
              >
                {isSubmitting ? 'İşleniyor...' : (actionType === 'approve' ? 'Onayla' : 'Reddet')}
              </button>
            </div>
          </div>
        </div>
      )}

    </div>
  );
}
