import React from 'react';
import {
  CheckSquare,
  Download,
  Edit2,
  PackageSearch,
  Plus,
  Search,
  SlidersHorizontal,
  Trash2,
  Upload,
  Wrench,
} from 'lucide-react';
import EmptyState from '../common/EmptyState';
import { normalizeImageUrl } from '../../utils/imageUrl';

/** Görsel yüklenemediğinde gösterilen gömülü (base64 gerektirmeyen) yer tutucu. */
const IMAGE_PLACEHOLDER = `data:image/svg+xml;utf8,${encodeURIComponent(
  '<svg xmlns="http://www.w3.org/2000/svg" width="44" height="44">' +
    '<rect width="44" height="44" fill="#f1f5f9"/>' +
    '<path d="M14 30l6-8 5 6 3-4 4 6z" fill="#94a3b8"/>' +
    '<circle cx="17" cy="16" r="3" fill="#94a3b8"/>' +
    '</svg>'
)}`;

export default function ProductTable({
  filteredProducts,
  searchQuery,
  setSearchQuery,
  openAddModal,
  openEditModal,
  handleDeleteProduct,
  handleResolveConflict,
  isStaff,
  selectedIds,
  onToggleSelect,
  onToggleSelectAll,
  onClearSelection,
  onExportCsv,
  onOpenImport,
  onOpenBulkEdit,
  onBulkDelete,
}) {
  const allSelected =
    filteredProducts.length > 0 &&
    filteredProducts.every((product) => selectedIds.has(product.id));
  const someSelected = filteredProducts.some((product) => selectedIds.has(product.id));

  return (
    <>
      {/* Header and Search Filters */}
      <div className="card filters-bar" style={{ flexWrap: 'wrap' }}>
        <div className="search-input-wrapper">
          <Search size={18} className="search-icon-inside" />
          <input
            type="text"
            className="search-input"
            placeholder="Ürün adı, barkod veya kategori ile arayın..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
          />
        </div>

        <div className="toolbar-actions">
          <button
            type="button"
            className="btn btn-secondary"
            onClick={onExportCsv}
            title="Mevcut görünümü CSV olarak indir"
          >
            <Download size={16} /> CSV Dışa Aktar
          </button>
          <button
            type="button"
            className="btn btn-secondary"
            onClick={onOpenImport}
            disabled={isStaff}
            title={isStaff ? 'Personel içe aktarma yapamaz' : 'CSV dosyasından ürün içe aktar'}
          >
            <Upload size={16} /> CSV İçe Aktar
          </button>
          <button className="btn btn-primary" onClick={openAddModal} disabled={isStaff}>
            <Plus size={18} /> Yeni Ürün Ekle
          </button>
        </div>
      </div>

      {selectedIds.size > 0 && (
        <div className="card bulk-bar">
          <div className="bulk-bar-info">
            <CheckSquare size={17} />
            <strong>{selectedIds.size}</strong> ürün seçildi
          </div>
          <div className="bulk-bar-actions">
            <button
              type="button"
              className="btn btn-secondary"
              onClick={onOpenBulkEdit}
              disabled={isStaff}
              title={isStaff ? 'Personel toplu düzenleme yapamaz' : 'Stok ve fiyatı toplu güncelle'}
            >
              <SlidersHorizontal size={15} /> Toplu Düzenle
            </button>
            <button
              type="button"
              className="btn btn-danger"
              onClick={onBulkDelete}
              disabled={isStaff}
              title={isStaff ? 'Personel silemez' : 'Seçili ürünleri sil'}
            >
              <Trash2 size={15} /> Toplu Sil
            </button>
            <button type="button" className="btn btn-secondary" onClick={onClearSelection}>
              Seçimi Temizle
            </button>
          </div>
        </div>
      )}

      {/* Products Table */}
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
                    onChange={() =>
                      onToggleSelectAll(filteredProducts.map((product) => product.id))
                    }
                    aria-label="Tüm ürünleri seç"
                  />
                </th>
                <th>Görsel</th>
                <th>Ürün Adı (TR / EN)</th>
                <th>Barkod</th>
                <th>Kategori</th>
                <th>Satış Fiyatı</th>
                <th>Stok</th>
                <th style={{ paddingRight: '24px', textAlign: 'right' }}>İşlemler</th>
              </tr>
            </thead>
            <tbody>
              {filteredProducts.map((p) => (
                <tr key={p.id} className={selectedIds.has(p.id) ? 'row-selected' : ''}>
                  <td style={{ paddingLeft: '24px' }}>
                    <input
                      type="checkbox"
                      className="row-checkbox"
                      checked={selectedIds.has(p.id)}
                      onChange={() => onToggleSelect(p.id)}
                      aria-label={`${p.turkishName} ürününü seç`}
                    />
                  </td>
                  <td>
                    <img
                      src={normalizeImageUrl(p.imageUrl) || IMAGE_PLACEHOLDER}
                      alt={p.turkishName}
                      style={{ width: '44px', height: '44px', borderRadius: '10px', objectFit: 'cover', border: '1px solid var(--border-color)' }}
                      onError={(e) => {
                        e.currentTarget.onerror = null;
                        e.currentTarget.src = IMAGE_PLACEHOLDER;
                      }}
                    />
                  </td>
                  <td>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
                      <div style={{ fontWeight: '700' }}>{p.turkishName}</div>
                      {!p.isAssigned && (
                        <span className="badge badge-danger" style={{ fontSize: '9px', padding: '2px 6px', backgroundColor: 'var(--danger-light)', color: 'var(--danger)' }}>
                          Şubede Yok
                        </span>
                      )}
                    </div>
                    <div style={{ fontSize: '11px', color: 'var(--text-muted)' }}>{p.name}</div>
                  </td>
                  <td style={{ fontFamily: 'var(--font-mono)', fontSize: '12px' }}>{p.barcode}</td>
                  <td>
                    <span className="badge badge-secondary">
                      {p.turkishCategory}
                    </span>
                  </td>
                  <td>
                    {!p.isAssigned ? (
                      <span style={{ color: 'var(--text-muted)', fontSize: '13px', fontStyle: 'italic' }}>Atanmadı</span>
                    ) : p.discountPrice ? (
                      <div>
                        <span style={{ fontWeight: 'bold', color: 'var(--success)' }}>{p.discountPrice.toFixed(2)} TL</span>
                        <span style={{ fontSize: '11px', color: 'var(--text-muted)', textDecoration: 'line-through', marginLeft: '6px' }}>{p.price.toFixed(2)} TL</span>
                      </div>
                    ) : (
                      <span style={{ fontWeight: 'bold' }}>{p.price.toFixed(2)} TL</span>
                    )}
                  </td>
                  <td>
                    <span className={`badge ${!p.isAssigned || p.stockQuantity <= 5 ? 'badge-danger' : 'badge-success'}`}>
                      {!p.isAssigned ? '0 Adet' : `${p.stockQuantity} Adet`}
                    </span>
                  </td>
                  <td style={{ paddingRight: '24px', textAlign: 'right' }}>
                    <div style={{ display: 'flex', gap: '8px', justifyContent: 'flex-end' }}>
                      {p.stockQuantity < 0 && (
                        <button
                          className="btn btn-warning btn-icon"
                          onClick={() => {
                            const newStock = window.prompt(`"${p.turkishName}" ürünü için çakışma çözülüyor.\nYeni stok miktarını girin:`, "0");
                            if (newStock !== null && newStock.trim() !== "") {
                              handleResolveConflict(p, newStock);
                            }
                          }}
                          title="Stok Çakışmasını Çöz"
                          disabled={isStaff}
                        >
                          <Wrench size={16} />
                        </button>
                      )}
                      <button
                        className="btn btn-secondary btn-icon"
                        onClick={() => openEditModal(p)}
                        title="Düzenle"
                        disabled={isStaff}
                      >
                        <Edit2 size={16} />
                      </button>
                      <button
                        className={`btn btn-danger btn-icon ${isStaff ? 'disabled' : ''}`}
                        onClick={() => handleDeleteProduct(p)}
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
              {filteredProducts.length === 0 && (
                <tr>
                  <td colSpan="8">
                    <EmptyState
                      icon={PackageSearch}
                      title={searchQuery ? 'Aramanızla eşleşen ürün yok' : 'Bu şubede henüz ürün yok'}
                      description={
                        searchQuery
                          ? `"${searchQuery}" için sonuç bulunamadı. Farklı bir barkod, ürün adı veya kategori deneyin.`
                          : 'Ürün kataloğu boş görünüyor. Yeni ürün ekleyebilir veya CSV ile toplu içe aktarabilirsiniz.'
                      }
                      action={
                        <button type="button" className="btn btn-primary" onClick={openAddModal} disabled={isStaff}>
                          <Plus size={16} /> Yeni Ürün Ekle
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
    </>
  );
}
