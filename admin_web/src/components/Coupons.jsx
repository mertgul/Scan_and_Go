import React, { useEffect, useMemo, useState } from 'react';
import { collection, deleteDoc, doc, onSnapshot, setDoc } from 'firebase/firestore';
import { db } from '../firebase';
import { commitBulkWrites, logAdminAction } from '../services/adminService';
import CsvImportModal from './common/CsvImportModal';
import EmptyState from './common/EmptyState';
import { downloadCsv, toCsv } from '../utils/csv';
import {
  AlertCircle,
  CheckSquare,
  Download,
  Percent,
  Plus,
  Search,
  Tag,
  Trash2,
  Upload,
  X,
} from 'lucide-react';

const COUPON_COLUMNS = [
  { key: 'code', label: 'code', required: true, example: 'INDIRIM30' },
  { key: 'discountPercent', label: 'discountPercent', required: true, type: 'number', min: 1, max: 100, example: '30' },
  { key: 'isActive', label: 'isActive', type: 'boolean', example: 'true' },
];

const roundPercent = (value) => Math.round(value * 10000) / 10000;

export default function Coupons({ userRole }) {
  const [coupons, setCoupons] = useState([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState('');
  const [selectedCodes, setSelectedCodes] = useState(new Set());

  // Modal & form states
  const [modalOpen, setModalOpen] = useState(false);
  const [code, setCode] = useState('');
  const [discountPercent, setDiscountPercent] = useState('');
  const [isActive, setIsActive] = useState(true);
  const [errorMsg, setErrorMsg] = useState('');

  // Toplu işlem ve CSV durumları
  const [bulkDiscountOpen, setBulkDiscountOpen] = useState(false);
  const [bulkDiscountMode, setBulkDiscountMode] = useState('set');
  const [bulkDiscountValue, setBulkDiscountValue] = useState('');
  const [importOpen, setImportOpen] = useState(false);
  const [isImporting, setIsImporting] = useState(false);

  const isStaff = userRole === 'staff';

  useEffect(() => {
    const unsubscribe = onSnapshot(collection(db, 'coupons'), (snapshot) => {
      const list = [];
      snapshot.forEach((doc) => {
        list.push({ id: doc.id, ...doc.data() });
      });
      setCoupons(list);
      setLoading(false);
    }, (error) => {
      console.error("Error reading coupons:", error);
      setLoading(false);
    });

    return () => unsubscribe();
  }, []);

  const filteredCoupons = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return coupons;
    return coupons.filter((coupon) =>
      String(coupon.code || '').toLowerCase().includes(q)
    );
  }, [coupons, searchQuery]);

  const openAddModal = () => {
    if (isStaff) return;
    setCode('');
    setDiscountPercent('');
    setIsActive(true);
    setErrorMsg('');
    setModalOpen(true);
  };

  const handleSaveCoupon = async (e) => {
    e.preventDefault();
    if (isStaff) return;
    if (!code || !discountPercent) {
      setErrorMsg('Lütfen tüm alanları doldurun.');
      return;
    }

    const cleanedCode = code.trim().toUpperCase();
    const percentVal = parseFloat(discountPercent);

    if (percentVal <= 0 || percentVal > 100) {
      setErrorMsg('İndirim oranı 1 ile 100 arasında olmalıdır.');
      return;
    }

    const couponData = {
      code: cleanedCode,
      discountPercent: percentVal / 100, // stored as decimal like 0.10 for 10%
      isActive: isActive
    };

    try {
      await setDoc(doc(db, 'coupons', cleanedCode), couponData);
      await logAdminAction({
        action: 'COUPON_SAVED',
        targetId: cleanedCode,
        details: { discountPercent: couponData.discountPercent, isActive },
      });
      setModalOpen(false);
    } catch (err) {
      console.error("Error saving coupon:", err);
      setErrorMsg('Kupon kaydedilirken hata oluştu: ' + err.message);
    }
  };

  const handleDeleteCoupon = async (c) => {
    if (isStaff) return;
    if (window.confirm(`"${c.code}" kupon kodunu silmek istediğinize emin misiniz?`)) {
      try {
        await deleteDoc(doc(db, 'coupons', c.code));
        await logAdminAction({
          action: 'COUPON_DELETED',
          targetId: c.code,
          details: { discountPercent: c.discountPercent },
        });
        setSelectedCodes((previous) => {
          const next = new Set(previous);
          next.delete(c.code);
          return next;
        });
      } catch (err) {
        console.error("Error deleting coupon:", err);
        alert('Kupon silinirken hata oluştu!');
      }
    }
  };

  const handleToggleStatus = async (c) => {
    if (isStaff) return;
    try {
      await setDoc(doc(db, 'coupons', c.code), {
        isActive: !c.isActive
      }, { merge: true });
      await logAdminAction({
        action: 'COUPON_SAVED',
        targetId: c.code,
        details: { isActive: !c.isActive, change: 'status_toggle' },
      });
    } catch (err) {
      console.error("Error toggling coupon status:", err);
      alert('Kupon durumu güncellenirken hata oluştu!');
    }
  };

  const toggleSelect = (couponCode) => {
    setSelectedCodes((previous) => {
      const next = new Set(previous);
      if (next.has(couponCode)) next.delete(couponCode);
      else next.add(couponCode);
      return next;
    });
  };

  const toggleSelectAll = () => {
    setSelectedCodes((previous) => {
      const allSelected =
        filteredCoupons.length > 0 &&
        filteredCoupons.every((coupon) => previous.has(coupon.code));
      const next = new Set(previous);
      if (allSelected) filteredCoupons.forEach((coupon) => next.delete(coupon.code));
      else filteredCoupons.forEach((coupon) => next.add(coupon.code));
      return next;
    });
  };

  const handleBulkToggle = async (active) => {
    if (isStaff || selectedCodes.size === 0) return;

    const operations = Array.from(selectedCodes).map((couponCode) => ({
      ref: doc(db, 'coupons', couponCode),
      data: { isActive: active },
      merge: true,
    }));

    try {
      await commitBulkWrites(operations);
      await logAdminAction({
        action: 'COUPONS_BULK_UPDATED',
        targetId: 'coupons',
        details: { count: selectedCodes.size, change: active ? 'activate' : 'deactivate' },
      });
      setSelectedCodes(new Set());
    } catch (err) {
      console.error('Error bulk toggling coupons:', err);
      alert('Toplu durum güncellemesi sırasında hata oluştu: ' + err.message);
    }
  };

  const openBulkDiscount = () => {
    if (isStaff) return;
    setBulkDiscountMode('set');
    setBulkDiscountValue('');
    setBulkDiscountOpen(true);
  };

  const handleApplyBulkDiscount = async () => {
    if (isStaff || selectedCodes.size === 0) return;

    const value = Number(bulkDiscountValue);
    if (!Number.isFinite(value) || value < 0 || value > 100) {
      alert('Geçerli bir yüzde değeri girin (0 - 100).');
      return;
    }

    const selectedCoupons = coupons.filter((coupon) => selectedCodes.has(coupon.code));
    const operations = selectedCoupons.map((coupon) => {
      const current = Number(coupon.discountPercent || 0);
      let nextPercent = current;

      if (bulkDiscountMode === 'set') {
        nextPercent = value / 100;
      } else if (bulkDiscountMode === 'increase') {
        nextPercent = current + value / 100;
      } else if (bulkDiscountMode === 'decrease') {
        nextPercent = current - value / 100;
      }

      nextPercent = Math.min(1, Math.max(0.01, roundPercent(nextPercent)));

      return {
        ref: doc(db, 'coupons', coupon.code),
        data: { discountPercent: nextPercent },
        merge: true,
      };
    });

    try {
      await commitBulkWrites(operations);
      await logAdminAction({
        action: 'COUPONS_BULK_UPDATED',
        targetId: 'coupons',
        details: {
          count: selectedCoupons.length,
          mode: bulkDiscountMode,
          value,
        },
      });
      setBulkDiscountOpen(false);
      setSelectedCodes(new Set());
    } catch (err) {
      console.error('Error bulk updating coupon discounts:', err);
      alert('Toplu indirim güncellemesi sırasında hata oluştu: ' + err.message);
    }
  };

  const handleBulkDelete = async () => {
    if (isStaff || selectedCodes.size === 0) return;
    if (!window.confirm(`${selectedCodes.size} kuponu kalıcı olarak silmek istediğinize emin misiniz?`)) {
      return;
    }

    const operations = Array.from(selectedCodes).map((couponCode) => ({
      ref: doc(db, 'coupons', couponCode),
      type: 'delete',
    }));

    try {
      await commitBulkWrites(operations);
      await logAdminAction({
        action: 'COUPONS_BULK_DELETED',
        targetId: 'coupons',
        details: { count: selectedCodes.size },
      });
      setSelectedCodes(new Set());
    } catch (err) {
      console.error('Error bulk deleting coupons:', err);
      alert('Toplu silme sırasında hata oluştu: ' + err.message);
    }
  };

  const handleExportCsv = () => {
    if (filteredCoupons.length === 0) {
      alert('Dışa aktarılacak kupon bulunamadı.');
      return;
    }

    const rows = filteredCoupons.map((coupon) => ({
      code: coupon.code,
      discountPercent: Math.round(Number(coupon.discountPercent || 0) * 10000) / 100,
      isActive: coupon.isActive ? 'true' : 'false',
    }));

    downloadCsv(
      `kuponlar-${new Date().toISOString().slice(0, 10)}.csv`,
      toCsv(rows, COUPON_COLUMNS)
    );

    logAdminAction({
      action: 'COUPONS_EXPORTED',
      targetId: 'coupons',
      details: { count: rows.length, query: searchQuery || '' },
    });
  };

  const handleImportCoupons = async (records) => {
    if (isStaff) return;
    setIsImporting(true);

    try {
      const now = new Date();
      const operations = records.map((row) => {
        const cleanedCode = String(row.code).trim().toUpperCase();
        return {
          ref: doc(db, 'coupons', cleanedCode),
          data: {
            code: cleanedCode,
            discountPercent: Number(row.discountPercent) / 100,
            isActive: Boolean(row.isActive),
            updatedAt: now,
          },
          merge: true,
        };
      });

      await commitBulkWrites(operations);
      await logAdminAction({
        action: 'COUPONS_IMPORTED',
        targetId: 'coupons',
        details: { count: records.length },
      });

      setImportOpen(false);
      setSelectedCodes(new Set());
      alert(`${records.length} kupon başarıyla içe aktarıldı.`);
    } catch (err) {
      console.error('Error importing coupons:', err);
      alert('Kuponlar içe aktarılırken hata oluştu: ' + err.message);
    } finally {
      setIsImporting(false);
    }
  };

  if (loading) {
    return (
      <div style={{ display: 'flex', flexGrow: 1, alignItems: 'center', justifyContent: 'center' }}>
        <div style={{ width: '40px', height: '40px', border: '4px solid var(--border-color)', borderTopColor: 'var(--primary)', borderRadius: '50%', animation: 'spin 1s linear infinite' }}></div>
      </div>
    );
  }

  const allSelected =
    filteredCoupons.length > 0 &&
    filteredCoupons.every((coupon) => selectedCodes.has(coupon.code));
  const someSelected = filteredCoupons.some((coupon) => selectedCodes.has(coupon.code));

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>

      {/* Header Bar */}
      <div className="card filters-bar" style={{ flexWrap: 'wrap' }}>
        <div className="search-input-wrapper">
          <Search size={18} className="search-icon-inside" />
          <input
            type="text"
            className="search-input"
            placeholder="Kupon kodu ile arayın..."
            value={searchQuery}
            onChange={(event) => setSearchQuery(event.target.value)}
          />
        </div>

        <div className="toolbar-actions">
          <button type="button" className="btn btn-secondary" onClick={handleExportCsv}>
            <Download size={16} /> CSV Dışa Aktar
          </button>
          <button
            type="button"
            className="btn btn-secondary"
            onClick={() => setImportOpen(true)}
            disabled={isStaff}
            title={isStaff ? 'Personel içe aktarma yapamaz' : 'CSV dosyasından kupon içe aktar'}
          >
            <Upload size={16} /> CSV İçe Aktar
          </button>
          <button className="btn btn-primary" onClick={openAddModal} disabled={isStaff}>
            <Plus size={18} /> Yeni Kupon Kodu Ekle
          </button>
        </div>
      </div>

      {selectedCodes.size > 0 && (
        <div className="card bulk-bar">
          <div className="bulk-bar-info">
            <CheckSquare size={17} />
            <strong>{selectedCodes.size}</strong> kupon seçildi
          </div>
          <div className="bulk-bar-actions">
            <button type="button" className="btn btn-secondary" onClick={() => handleBulkToggle(true)}>
              Aktif Yap
            </button>
            <button type="button" className="btn btn-secondary" onClick={() => handleBulkToggle(false)}>
              Pasif Yap
            </button>
            <button type="button" className="btn btn-secondary" onClick={openBulkDiscount}>
              <Percent size={15} /> İndirim Güncelle
            </button>
            <button type="button" className="btn btn-danger" onClick={handleBulkDelete}>
              <Trash2 size={15} /> Toplu Sil
            </button>
            <button type="button" className="btn btn-secondary" onClick={() => setSelectedCodes(new Set())}>
              Seçimi Temizle
            </button>
          </div>
        </div>
      )}

      {/* Coupons Table */}
      <div className="card" style={{ padding: '0px' }}>
        <div className="table-container">
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ paddingLeft: '24px', width: '40px' }}>
                  <input
                    type="checkbox"
                    className="row-checkbox"
                    checked={allSelected}
                    ref={(element) => {
                      if (element) element.indeterminate = someSelected && !allSelected;
                    }}
                    onChange={toggleSelectAll}
                    aria-label="Tüm kuponları seç"
                  />
                </th>
                <th>Kupon Kodu</th>
                <th>İndirim Oranı</th>
                <th>Decimal Karşılığı</th>
                <th>Durum</th>
                <th style={{ paddingRight: '24px', textAlign: 'right' }}>İşlemler</th>
              </tr>
            </thead>
            <tbody>
              {filteredCoupons.map((c) => (
                <tr key={c.code} className={selectedCodes.has(c.code) ? 'row-selected' : ''}>
                  <td style={{ paddingLeft: '24px' }}>
                    <input
                      type="checkbox"
                      className="row-checkbox"
                      checked={selectedCodes.has(c.code)}
                      onChange={() => toggleSelect(c.code)}
                      aria-label={`${c.code} kuponunu seç`}
                    />
                  </td>
                  <td>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                      <div style={{ backgroundColor: 'var(--primary-light)', color: 'var(--primary)', width: '32px', height: '32px', borderRadius: 'var(--radius-sm)', display: 'flex', alignItems: 'center', justifyContent: 'center', flexShrink: 0 }}>
                        <Tag size={16} />
                      </div>
                      <span style={{ fontFamily: 'var(--font-mono)', fontWeight: 600, fontSize: '13px', color: 'var(--text-primary)' }}>{c.code}</span>
                    </div>
                  </td>
                  <td style={{ fontWeight: 600, color: 'var(--primary)' }}>
                    %{Math.round((c.discountPercent || 0) * 100)} İndirim
                  </td>
                  <td style={{ fontFamily: 'var(--font-mono)', color: 'var(--text-secondary)' }}>
                    {c.discountPercent}
                  </td>
                  <td>
                    <button
                      onClick={() => handleToggleStatus(c)}
                      className={`badge ${c.isActive ? 'badge-success' : 'badge-danger'}`}
                      style={{ border: 'none', cursor: isStaff ? 'not-allowed' : 'pointer', opacity: isStaff ? 0.6 : 1 }}
                      title={isStaff ? 'Personel durumu değiştiremez' : 'Durumu değiştirmek için tıklayın'}
                      disabled={isStaff}
                    >
                      {c.isActive ? 'Aktif' : 'Pasif'}
                    </button>
                  </td>
                  <td style={{ paddingRight: '24px', textAlign: 'right' }}>
                    <button
                      className={`btn btn-danger btn-icon ${isStaff ? 'disabled' : ''}`}
                      onClick={() => handleDeleteCoupon(c)}
                      disabled={isStaff}
                      title={isStaff ? 'Personel silemez' : 'Sil'}
                      style={{ opacity: isStaff ? 0.4 : 1, cursor: isStaff ? 'not-allowed' : 'pointer' }}
                    >
                      <Trash2 size={16} />
                    </button>
                  </td>
                </tr>
              ))}
              {filteredCoupons.length === 0 && (
                <tr>
                  <td colSpan="6">
                    <EmptyState
                      icon={Tag}
                      title={searchQuery ? 'Aramanızla eşleşen kupon yok' : 'Henüz kupon oluşturulmadı'}
                      description={
                        searchQuery
                          ? `"${searchQuery}" için kupon bulunamadı. Farklı bir kod deneyin.`
                          : 'Kampanya kuponları oluşturarak indirimleri yönetebilirsiniz.'
                      }
                      action={
                        <button type="button" className="btn btn-primary" onClick={openAddModal} disabled={isStaff}>
                          <Plus size={16} /> Yeni Kupon Ekle
                        </button>
                      }
                    />
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Add Coupon Modal */}
      {modalOpen && (
        <div className="modal-overlay">
          <div className="modal-content" style={{ maxWidth: '380px' }}>
            <div className="modal-header">
              <h3 className="modal-title">Yeni Kupon Kodu</h3>
              <button
                type="button"
                className="modal-close-btn"
                onClick={() => setModalOpen(false)}
                data-modal-close
                aria-label="Kapat"
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSaveCoupon}>
              <div className="modal-body">

                {errorMsg && (
                  <div className="alert alert-danger">
                    <AlertCircle size={16} style={{ flexShrink: 0 }} />
                    <span>{errorMsg}</span>
                  </div>
                )}

                <div className="form-group">
                  <label className="form-label">Kupon Kodu *</label>
                  <input
                    type="text"
                    className="form-input"
                    placeholder="Örn: INDIRIM30"
                    value={code}
                    onChange={(e) => setCode(e.target.value)}
                    style={{ textTransform: 'uppercase' }}
                  />
                </div>

                <div className="form-group">
                  <label className="form-label">İndirim Yüzdesi (%) *</label>
                  <div style={{ position: 'relative' }}>
                    <Percent size={16} className="search-icon-inside" style={{ left: '12px' }} />
                    <input
                      type="number"
                      className="form-input"
                      style={{ paddingLeft: '38px', width: '100%' }}
                      placeholder="10"
                      value={discountPercent}
                      onChange={(e) => setDiscountPercent(e.target.value)}
                    />
                  </div>
                </div>

                <div className="form-group" style={{ flexDirection: 'row', alignItems: 'center', gap: '10px', marginTop: '6px' }}>
                  <input
                    type="checkbox"
                    id="isActive"
                    checked={isActive}
                    onChange={(e) => setIsActive(e.target.checked)}
                    style={{ width: '18px', height: '18px', cursor: 'pointer', accentColor: 'var(--primary)' }}
                  />
                  <label htmlFor="isActive" style={{ fontWeight: 500, fontSize: '13px', cursor: 'pointer' }}>Kuponu hemen aktif et</label>
                </div>

              </div>

              <div className="modal-footer">
                <button type="button" className="btn btn-secondary" onClick={() => setModalOpen(false)}>
                  Kapat
                </button>
                <button type="submit" className="btn btn-primary">
                  Kupon Oluştur
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {bulkDiscountOpen && (
        <div className="modal-overlay">
          <div className="modal-content" style={{ maxWidth: '420px' }}>
            <div className="modal-header">
              <div>
                <h3 className="modal-title">Toplu İndirim Güncelle</h3>
                <p className="card-subtitle">{selectedCodes.size} kupon seçildi</p>
              </div>
              <button
                type="button"
                className="modal-close-btn"
                onClick={() => setBulkDiscountOpen(false)}
                data-modal-close
                aria-label="Kapat"
              >
                <X size={20} />
              </button>
            </div>
            <div className="modal-body">
              <div className="form-group">
                <label className="form-label">İşlem</label>
                <select
                  className="form-input"
                  value={bulkDiscountMode}
                  onChange={(event) => setBulkDiscountMode(event.target.value)}
                >
                  <option value="set">Yeni yüzde ata</option>
                  <option value="increase">Yüzde puan artır</option>
                  <option value="decrease">Yüzde puan azalt</option>
                </select>
              </div>
              <div className="form-group">
                <label className="form-label">Değer (%)</label>
                <input
                  type="number"
                  className="form-input"
                  min="0"
                  max="100"
                  step="0.5"
                  placeholder="Örn: 10"
                  value={bulkDiscountValue}
                  onChange={(event) => setBulkDiscountValue(event.target.value)}
                />
              </div>
              <div className="alert alert-info">
                <Percent size={16} />
                <span>Sonuç oranı %1 ile %100 arasında sınırlandırılır.</span>
              </div>
            </div>
            <div className="modal-footer">
              <button type="button" className="btn btn-secondary" onClick={() => setBulkDiscountOpen(false)}>
                İptal
              </button>
              <button type="button" className="btn btn-primary" onClick={handleApplyBulkDiscount}>
                Uygula
              </button>
            </div>
          </div>
        </div>
      )}

      {importOpen && (
        <CsvImportModal
          title="Kuponları CSV ile İçe Aktar"
          description="Kupon kodu ve indirim yüzdesi zorunludur. Yüzde değeri 1-100 arasında olmalıdır."
          columns={COUPON_COLUMNS}
          uniqueKey="code"
          onClose={() => setImportOpen(false)}
          onConfirm={handleImportCoupons}
          isProcessing={isImporting}
        />
      )}

    </div>
  );
}
