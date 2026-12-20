import React from 'react';
import { MapPin, Map, Edit2, Trash2, Store } from 'lucide-react';
import EmptyState from '../common/EmptyState';

export default function StoreTable({
  stores,
  searchQuery,
  openMapEditor,
  openEditModal,
  handleDeleteStore,
  isStaff,
}) {
  return (
    <div className="card" style={{ padding: '0px' }}>
      <div className="table-container">
        <table className="data-table">
          <thead>
            <tr>
              <th style={{ paddingLeft: '24px' }}>Şube Adı</th>
              <th>Adres</th>
              <th>Enlem (Latitude)</th>
              <th>Boylam (Longitude)</th>
              <th>Etki Çapı (Geofence)</th>
              <th style={{ paddingRight: '24px', textAlign: 'right' }}>İşlemler</th>
            </tr>
          </thead>
          <tbody>
            {stores.map((s) => (
              <tr key={s.id}>
                <td style={{ paddingLeft: '24px' }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                    <div style={{ backgroundColor: 'var(--primary-light)', color: 'var(--primary)', width: '32px', height: '32px', borderRadius: '8px', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                      <MapPin size={16} />
                    </div>
                    <span style={{ fontWeight: '800', fontSize: '15px' }}>{s.name}</span>
                  </div>
                </td>
                <td style={{ fontSize: '13px', color: 'var(--text-secondary)' }}>{s.address}</td>
                <td style={{ fontFamily: 'var(--font-mono)' }}>{s.latitude}</td>
                <td style={{ fontFamily: 'var(--font-mono)' }}>{s.longitude}</td>
                <td>
                  <span className="badge badge-secondary">
                    {s.radiusInMeters} metre
                  </span>
                </td>
                <td style={{ paddingRight: '24px', textAlign: 'right' }}>
                  <div style={{ display: 'flex', gap: '8px', justifyContent: 'flex-end' }}>
                    <button
                      className="btn btn-secondary btn-icon"
                      onClick={() => openMapEditor(s)}
                      disabled={isStaff}
                      title={isStaff ? 'Personel haritayı düzenleyemez' : 'Mağaza Harita Yerleşimini Çiz'}
                      style={{ color: 'var(--primary)', opacity: isStaff ? 0.4 : 1, cursor: isStaff ? 'not-allowed' : 'pointer' }}
                    >
                      <Map size={16} />
                    </button>
                    <button className="btn btn-secondary btn-icon" onClick={() => openEditModal(s)} title="Düzenle" disabled={isStaff}>
                      <Edit2 size={16} />
                    </button>
                    <button
                      className={`btn btn-danger btn-icon ${isStaff ? 'disabled' : ''}`}
                      onClick={() => handleDeleteStore(s)}
                      disabled={isStaff}
                      title={isStaff ? 'Personel silemez' : 'Sil'}
                      style={{ opacity: isStaff ? 0.4 : 1, cursor: isStaff ? 'not-allowed' : 'pointer' }}
                    >
                      <Trash2 size={16} />
                    </button>
                  </div>
                </td>
              </tr>
            ))}
            {stores.length === 0 && (
              <tr>
                <td colSpan="6">
                  <EmptyState
                    icon={Store}
                    title={searchQuery ? 'Aramanızla eşleşen şube yok' : 'Henüz şube tanımlanmadı'}
                    description={
                      searchQuery
                        ? `"${searchQuery}" için şube adı, adres veya ID eşleşmesi bulunamadı.`
                        : 'Şube ekleyerek konum, geofence ve mağaza haritası ayarlarını yönetebilirsiniz.'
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
  );
}
