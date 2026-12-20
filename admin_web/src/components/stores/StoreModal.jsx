import React from 'react';
import { X, AlertCircle } from 'lucide-react';

export default function StoreModal({
  modalOpen,
  setModalOpen,
  editingStore,
  name,
  setName,
  address,
  setAddress,
  latitude,
  setLatitude,
  longitude,
  setLongitude,
  radiusInMeters,
  setRadiusInMeters,
  errorMsg,
  handleSaveStore
}) {
  if (!modalOpen) return null;

  return (
    <div className="modal-overlay">
      <div className="modal-content" style={{ maxWidth: '420px' }}>
        <div className="modal-header">
          <h3 className="modal-title">{editingStore ? 'Şube Bilgilerini Düzenle' : 'Yeni Şube Ekle'}</h3>
          <button type="button" onClick={() => setModalOpen(false)} data-modal-close aria-label="Kapat" style={{ border: 'none', background: 'transparent', cursor: 'pointer', color: 'var(--text-muted)' }}>
            <X size={20} />
          </button>
        </div>
        
        <form onSubmit={handleSaveStore}>
          <div className="modal-body">
            
            {errorMsg && (
              <div className="alert alert-danger">
                <AlertCircle size={16} style={{ flexShrink: 0 }} />
                <span>{errorMsg}</span>
              </div>
            )}

            <div className="form-group">
              <label className="form-label">Şube Adı *</label>
              <input
                type="text"
                className="form-input"
                placeholder="Örn: Kadıköy Şubesi"
                value={name}
                onChange={(e) => setName(e.target.value)}
              />
            </div>

            <div className="form-group">
              <label className="form-label">Adres Açıklaması *</label>
              <input
                type="text"
                className="form-input"
                placeholder="Şube açık adresi..."
                value={address}
                onChange={(e) => setAddress(e.target.value)}
              />
            </div>

            <div className="form-row">
              <div className="form-group">
                <label className="form-label">Enlem (Latitude) *</label>
                <input
                  type="text"
                  className="form-input"
                  placeholder="Örn: 40.9901"
                  value={latitude}
                  onChange={(e) => setLatitude(e.target.value)}
                />
              </div>
              <div className="form-group">
                <label className="form-label">Boylam (Longitude) *</label>
                <input
                  type="text"
                  className="form-input"
                  placeholder="Örn: 29.0250"
                  value={longitude}
                  onChange={(e) => setLongitude(e.target.value)}
                />
              </div>
            </div>

            <div className="form-group">
              <label className="form-label">Geofence Etki Çapı (Metre) *</label>
              <input
                type="number"
                className="form-input"
                value={radiusInMeters}
                onChange={(e) => setRadiusInMeters(e.target.value)}
              />
            </div>

          </div>
          
          <div className="modal-footer">
            <button type="button" className="btn btn-secondary" onClick={() => setModalOpen(false)}>
              Kapat
            </button>
            <button type="submit" className="btn btn-primary">
              {editingStore ? 'Değişiklikleri Kaydet' : 'Şube Ekle'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
