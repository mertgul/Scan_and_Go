import React, { useState } from 'react';
import { X, Shield, History, User, Plus, Minus, AlertCircle, Calendar } from 'lucide-react';

export default function UserModal({
  selectedUser,
  onClose,
  onUpdateUser,
  userReceipts,
  isStaff
}) {
  const [modalTab, setModalTab] = useState('details'); // 'details' | 'history'
  const [adjustType, setAdjustType] = useState('add'); // 'add' | 'subtract'
  const [adjustAmount, setAdjustAmount] = useState('');
  const [adjustPointsType, setAdjustPointsType] = useState('add'); // 'add' | 'subtract'
  const [adjustPointsAmount, setAdjustPointsAmount] = useState('');
  const [newRole, setNewRole] = useState(selectedUser.role || 'customer');
  const [actionError, setActionError] = useState('');
  const [actionSuccess, setActionSuccess] = useState('');
  
  // Selected receipt sub-detail
  const [selectedReceipt, setSelectedReceipt] = useState(null);

  const handleSave = async (e) => {
    e.preventDefault();
    if (isStaff) return;
    setActionError('');
    setActionSuccess('');

    // Form validation
    let parsedAmount = null;
    if (adjustAmount) {
      parsedAmount = parseFloat(adjustAmount);
      if (isNaN(parsedAmount) || parsedAmount < 0) {
        setActionError('Lütfen geçerli pozitif bir tutar girin.');
        return;
      }
      
      const currentBalance = Number(selectedUser.balance || 0);
      if (adjustType === 'subtract' && currentBalance - parsedAmount < 0) {
        setActionError('Kullanıcının bakiyesi eksiye düşemez! En fazla ' + currentBalance + ' TL düşebilirsiniz.');
        return;
      }
    }

    let parsedPoints = null;
    if (adjustPointsAmount) {
      parsedPoints = parseInt(adjustPointsAmount);
      if (isNaN(parsedPoints) || parsedPoints < 0) {
        setActionError('Lütfen geçerli pozitif bir puan girin.');
        return;
      }
      
      const currentPoints = Number(selectedUser.loyaltyPoints || 0);
      if (adjustPointsType === 'subtract' && currentPoints - parsedPoints < 0) {
        setActionError('Kullanıcının puanı eksiye düşemez! En fazla ' + currentPoints + ' Puan düşebilirsiniz.');
        return;
      }
    }

    const success = await onUpdateUser(newRole, adjustType, parsedAmount, adjustPointsType, parsedPoints);
    if (success) {
      setActionSuccess('Kullanıcı bilgileri başarıyla güncellendi.');
      setAdjustAmount('');
      setAdjustPointsAmount('');
    } else {
      setActionError('Güncelleme sırasında veritabanı hatası oluştu.');
    }
  };

  const applyQuickBalance = (amt) => {
    setAdjustType('add');
    setAdjustAmount(amt.toString());
  };

  return (
    <div className="modal-overlay">
      <div className="modal-content" style={{ maxWidth: '520px' }}>
        <div className="modal-header">
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
            <div className="user-avatar" style={{ margin: 0, width: '36px', height: '36px', borderRadius: '8px' }}>
              <User size={16} />
            </div>
            <div>
              <h3 className="modal-title">{selectedUser.displayName || selectedUser.username}</h3>
              <span style={{ fontSize: '11px', color: 'var(--text-muted)' }}>{selectedUser.email}</span>
            </div>
          </div>
          <button type="button" onClick={onClose} data-modal-close aria-label="Kapat" style={{ border: 'none', background: 'transparent', cursor: 'pointer', color: 'var(--text-muted)' }}>
            <X size={20} />
          </button>
        </div>

        {/* Modal Tabs Menu */}
        <div style={{ display: 'flex', borderBottom: '1px solid var(--border-color)', backgroundColor: 'var(--bg-accent)', padding: '4px' }}>
          <button 
            type="button" 
            className="btn" 
            onClick={() => { setModalTab('details'); setSelectedReceipt(null); }}
            style={{
              flexGrow: 1, 
              backgroundColor: modalTab === 'details' ? 'var(--bg-card)' : 'transparent',
              color: modalTab === 'details' ? 'var(--primary)' : 'var(--text-secondary)',
              borderRadius: 'var(--radius-sm)',
              padding: '10px',
              boxShadow: modalTab === 'details' ? '0 1px 2px rgba(16, 24, 40, 0.06)' : 'none'
            }}
          >
            <Shield size={16} /> Profil & Yetki
          </button>
          <button 
            type="button" 
            className="btn" 
            onClick={() => { setModalTab('history'); setSelectedReceipt(null); }}
            style={{
              flexGrow: 1, 
              backgroundColor: modalTab === 'history' ? 'var(--bg-card)' : 'transparent',
              color: modalTab === 'history' ? 'var(--primary)' : 'var(--text-secondary)',
              borderRadius: 'var(--radius-sm)',
              padding: '10px',
              boxShadow: modalTab === 'history' ? '0 1px 2px rgba(16, 24, 40, 0.06)' : 'none'
            }}
          >
            <History size={16} /> Alışveriş Geçmişi ({userReceipts.length})
          </button>
        </div>

        {/* Modal Tab 1: Profile Details & Wallet adjustment */}
        {modalTab === 'details' && (
          <form onSubmit={handleSave}>
            <div className="modal-body" style={{ gap: '16px' }}>
              
              {actionError && (
                <div className="alert alert-danger">
                  <AlertCircle size={16} style={{ flexShrink: 0 }} />
                  <span>{actionError}</span>
                </div>
              )}

              {actionSuccess && (
                <div className="alert alert-success">
                  <Shield size={16} style={{ flexShrink: 0 }} />
                  <span>{actionSuccess}</span>
                </div>
              )}

              {isStaff && (
                <div className="alert alert-warning">
                  <AlertCircle size={16} style={{ flexShrink: 0 }} />
                  <span>Yetki rolü, bakiye ve sadakat puanı yalnızca sistem yöneticisi (admin) tarafından değiştirilebilir.</span>
                </div>
              )}

              {/* General details list */}
              <div style={{ padding: '16px', backgroundColor: 'var(--bg-accent)', borderRadius: 'var(--radius-sm)', fontSize: '13px', display: 'flex', flexDirection: 'column', gap: '8px' }}>
                <div><strong>Üye Benzersiz Kodu (UID):</strong> <span style={{ fontFamily: 'var(--font-mono)' }}>{selectedUser.uid}</span></div>
                <div><strong>Cüzdan Durumu:</strong> <span style={{ fontWeight: 600, color: 'var(--primary)' }}>{Number(selectedUser.balance || 0).toFixed(2)} TL bakiye mevcut</span></div>
                <div><strong>Sadakat Puanı:</strong> <span style={{ fontWeight: 600, color: 'var(--warning)' }}>{Number(selectedUser.loyaltyPoints || 0)} Puan mevcut</span></div>
              </div>

              {/* Role Selector dropdown */}
              <div className="form-group">
                <label className="form-label">Sistem Yetki Rolü</label>
                <select 
                  className="form-input" 
                  value={newRole} 
                  onChange={(e) => setNewRole(e.target.value)}
                  disabled={isStaff}
                  style={{ cursor: isStaff ? 'not-allowed' : 'pointer' }}
                >
                  <option value="customer">Müşteri (customer)</option>
                  <option value="staff">Personel (staff)</option>
                  <option value="manager">Müdür (manager)</option>
                  <option value="admin">Yönetici (admin)</option>
                </select>
              </div>

              {/* Wallet Balance Adjuster */}
              <div style={{ borderTop: '1px solid var(--border-color)', paddingTop: '16px' }}>
                <label className="form-label" style={{ marginBottom: '8px', display: 'block' }}>Cüzdan Bakiye Düzenleme</label>
                <div style={{ display: 'flex', gap: '10px', marginBottom: '12px' }}>
                  <button 
                    type="button" 
                    onClick={() => setAdjustType('add')} 
                    className={`btn ${adjustType === 'add' ? 'btn-primary' : 'btn-secondary'}`}
                    style={{ flexGrow: 1 }}
                  >
                    <Plus size={16} /> Bakiye Yükle
                  </button>
                  <button 
                    type="button" 
                    onClick={() => setAdjustType('subtract')} 
                    className={`btn ${adjustType === 'subtract' ? 'btn-primary' : 'btn-secondary'}`}
                    style={{ flexGrow: 1 }}
                  >
                    <Minus size={16} /> Bakiye Düş
                  </button>
                </div>

                <div style={{ position: 'relative', marginBottom: '12px' }}>
                  <span className="search-icon-inside" style={{ left: '12px', fontSize: '14px', fontWeight: 'bold', color: 'var(--text-secondary)' }}>TL</span>
                  <input
                    type="number"
                    step="0.01"
                    className="form-input"
                    style={{ paddingLeft: '38px', width: '100%' }}
                    placeholder="Miktar girin (Örn: 50.00)"
                    value={adjustAmount}
                    onChange={(e) => setAdjustAmount(e.target.value)}
                    disabled={isStaff}
                  />
                </div>

                {/* Pre-defined quick buttons */}
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr 1fr 1fr', gap: '8px' }}>
                  <button type="button" onClick={() => applyQuickBalance(20)} disabled={isStaff} className="btn btn-secondary" style={{ padding: '0 8px', fontSize: '12px' }}>+20</button>
                  <button type="button" onClick={() => applyQuickBalance(50)} disabled={isStaff} className="btn btn-secondary" style={{ padding: '0 8px', fontSize: '12px' }}>+50</button>
                  <button type="button" onClick={() => applyQuickBalance(100)} disabled={isStaff} className="btn btn-secondary" style={{ padding: '0 8px', fontSize: '12px' }}>+100</button>
                  <button type="button" onClick={() => applyQuickBalance(200)} disabled={isStaff} className="btn btn-secondary" style={{ padding: '0 8px', fontSize: '12px' }}>+200</button>
                </div>
              </div>

              {/* Loyalty Points Adjuster */}
              <div style={{ borderTop: '1px solid var(--border-color)', paddingTop: '16px', marginTop: '8px' }}>
                <label className="form-label" style={{ marginBottom: '8px', display: 'block' }}>Sadakat Puanı Düzenleme</label>
                <div style={{ display: 'flex', gap: '10px', marginBottom: '12px' }}>
                  <button 
                    type="button" 
                    onClick={() => setAdjustPointsType('add')} 
                    className={`btn ${adjustPointsType === 'add' ? 'btn-primary' : 'btn-secondary'}`}
                    style={{ flexGrow: 1 }}
                  >
                    <Plus size={16} /> Puan Ekle
                  </button>
                  <button 
                    type="button" 
                    onClick={() => setAdjustPointsType('subtract')} 
                    className={`btn ${adjustPointsType === 'subtract' ? 'btn-primary' : 'btn-secondary'}`}
                    style={{ flexGrow: 1 }}
                  >
                    <Minus size={16} /> Puan Düş
                  </button>
                </div>

                <div style={{ position: 'relative', marginBottom: '12px' }}>
                  <span className="search-icon-inside" style={{ left: '12px', fontSize: '14px', fontWeight: 'bold', color: 'var(--warning)' }}>Puan</span>
                  <input
                    type="number"
                    step="1"
                    className="form-input"
                    style={{ paddingLeft: '48px', width: '100%' }}
                    placeholder="Miktar girin (Örn: 100)"
                    value={adjustPointsAmount}
                    onChange={(e) => setAdjustPointsAmount(e.target.value)}
                    disabled={isStaff}
                  />
                </div>
              </div>

            </div>
            <div className="modal-footer">
              <button type="button" className="btn btn-secondary" onClick={onClose}>
                Kapat
              </button>
              <button type="submit" className="btn btn-primary" disabled={isStaff} title={isStaff ? 'Yalnızca admin düzenleyebilir' : undefined}>
                Değişiklikleri Kaydet
              </button>
            </div>
          </form>
        )}

        {/* Modal Tab 2: User Receipt History List */}
        {modalTab === 'history' && (
          <div className="modal-body" style={{ maxHeight: '420px', gap: '12px' }}>
            {!selectedReceipt ? (
              <>
                {userReceipts.map((r) => {
                  const dateObj = new Date(r.date);
                  const dateStr = dateObj.toLocaleString('tr-TR', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });
                  return (
                    <div 
                      key={r.id}
                      className="card"
                      style={{
                        padding: '16px',
                        display: 'flex',
                        justifyContent: 'space-between',
                        alignItems: 'center',
                        cursor: 'pointer',
                        border: '1px solid var(--border-color)',
                        backgroundColor: 'var(--bg-accent)'
                      }}
                      onClick={() => setSelectedReceipt(r)}
                    >
                      <div>
                        <div style={{ fontWeight: 600, fontFamily: 'var(--font-mono)' }}>{r.id}</div>
                        <div style={{ fontSize: '11px', color: 'var(--text-secondary)', display: 'flex', alignItems: 'center', gap: '4px', marginTop: '4px' }}>
                          <Calendar size={12} /> {dateStr}
                        </div>
                      </div>
                      <div style={{ textAlign: 'right' }}>
                        <div style={{ fontWeight: 600, color: 'var(--primary)' }}>{Number(r.totalAmount || 0).toFixed(2)} TL</div>
                        <span style={{ fontSize: '11px', color: 'var(--text-muted)' }}>{r.items ? r.items.length : 0} Ürün</span>
                      </div>
                    </div>
                  );
                })}
                {userReceipts.length === 0 && (
                  <div style={{ textAlign: 'center', padding: '32px', color: 'var(--text-muted)', fontSize: '13px' }}>
                    Bu üye henüz hiçbir alışveriş yapmadı.
                  </div>
                )}
              </>
            ) : (
              // Receipt Detail Paper inside inspector
              <div>
                <button 
                  className="btn btn-secondary" 
                  style={{ padding: '6px 12px', fontSize: '11px', marginBottom: '12px' }}
                  onClick={() => setSelectedReceipt(null)}
                >
                  ← Listeye Dön
                </button>
                
                <div className="receipt-paper">
                  <div style={{ textAlign: 'center', marginBottom: '14px' }}>
                    <h4 style={{ fontSize: '14px', fontWeight: 600 }}>SCAN & GO MARKET</h4>
                    <p style={{ fontSize: '11px', color: 'var(--text-secondary)' }}>Müşteri Alışveriş Fişi</p>
                  </div>

                  <div style={{ display: 'flex', flexDirection: 'column', gap: '4px', fontSize: '11px', color: 'var(--text-secondary)' }}>
                    <div><strong>FİŞ NO:</strong> {selectedReceipt.id}</div>
                    <div><strong>TARİH:</strong> {new Date(selectedReceipt.date).toLocaleString('tr-TR')}</div>
                    <div><strong>ÖDEME YÖNTEMİ:</strong> {selectedReceipt.paymentMethod === 'Credit Card' ? 'Kredi Kartı' : (selectedReceipt.paymentMethod === 'Wallet' || selectedReceipt.paymentMethod === 'Cüzdan' ? 'Cüzdan' : selectedReceipt.paymentMethod)}</div>
                  </div>

                  <div className="receipt-divider"></div>

                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    {selectedReceipt.items && selectedReceipt.items.map((item, idx) => {
                      const price = item.product?.discountPrice || item.product?.price || 0;
                      return (
                        <div key={idx} style={{ display: 'flex', justifyContent: 'space-between', fontSize: '12px' }}>
                          <span>{item.product?.turkishName || item.product?.name} (x{item.quantity})</span>
                          <span>{(price * item.quantity).toFixed(2)} TL</span>
                        </div>
                      );
                    })}
                  </div>

                  <div className="receipt-divider"></div>

                  <div style={{ display: 'flex', flexDirection: 'column', gap: '4px', fontSize: '12px' }}>
                    <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                      <span>Ara Toplam:</span>
                      <span>{Number(selectedReceipt.subtotal || 0).toFixed(2)} TL</span>
                    </div>
                    {Number(selectedReceipt.savings || 0) > 0 && (
                      <div style={{ display: 'flex', justifyContent: 'space-between', color: 'var(--danger)' }}>
                        <span>Kupon İndirimi:</span>
                        <span>-{Number(selectedReceipt.savings || 0).toFixed(2)} TL</span>
                      </div>
                    )}
                    <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                      <span>KDV (%10):</span>
                      <span>{Number(selectedReceipt.tax || 0).toFixed(2)} TL</span>
                    </div>
                    <div className="receipt-divider" style={{ borderStyle: 'solid' }}></div>
                    <div style={{ display: 'flex', justifyContent: 'space-between', fontWeight: 600 }}>
                      <span>TOPLAM:</span>
                      <span>{Number(selectedReceipt.totalAmount || 0).toFixed(2)} TL</span>
                    </div>
                  </div>
                </div>
              </div>
            )}
          </div>
        )}

      </div>
    </div>
  );
}
