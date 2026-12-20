import React from 'react';

export default function ProductFormFields({
  name, setName,
  turkishName, setTurkishName,
  category, setCategory,
  turkishCategory, setTurkishCategory,
  description, setDescription,
  turkishDescription, setTurkishDescription,
  price, setPrice,
  costPrice, setCostPrice,
  discountPrice, setDiscountPrice,
  stockQuantity, setStockQuantity,
  requiresAgeCheck, setRequiresAgeCheck,
  hasSecurityTag, setHasSecurityTag,
  aisle, setAisle,
  turkishAisle, setTurkishAisle,
  aisleX, setAisleX,
  aisleY, setAisleY,
  imageUrl, setImageUrl
}) {
  return (
    <>
      {/* Names */}
      <div className="form-row">
        <div className="form-group">
          <label className="form-label">Ürün Adı (TR) *</label>
          <input
            type="text"
            className="form-input"
            placeholder="Örn: Jacobs Kahve"
            value={turkishName}
            onChange={(e) => setTurkishName(e.target.value)}
          />
        </div>
        <div className="form-group">
          <label className="form-label">Ürün Adı (EN) *</label>
          <input
            type="text"
            className="form-input"
            placeholder="Örn: Jacobs Coffee"
            value={name}
            onChange={(e) => setName(e.target.value)}
          />
        </div>
      </div>

      {/* Categories */}
      <div className="form-row">
        <div className="form-group">
          <label className="form-label">Kategori (TR) *</label>
          <input
            type="text"
            className="form-input"
            placeholder="Örn: İçecek"
            value={turkishCategory}
            onChange={(e) => setTurkishCategory(e.target.value)}
          />
        </div>
        <div className="form-group">
          <label className="form-label">Category (EN) *</label>
          <input
            type="text"
            className="form-input"
            placeholder="Örn: Beverage"
            value={category}
            onChange={(e) => setCategory(e.target.value)}
          />
        </div>
      </div>

      {/* Descriptions */}
      <div className="form-row">
        <div className="form-group">
          <label className="form-label">Açıklama (TR)</label>
          <input
            type="text"
            className="form-input"
            placeholder="Örn: Yumuşak İçim"
            value={turkishDescription}
            onChange={(e) => setTurkishDescription(e.target.value)}
          />
        </div>
        <div className="form-group">
          <label className="form-label">Description (EN)</label>
          <input
            type="text"
            className="form-input"
            placeholder="Örn: Smooth Blend"
            value={description}
            onChange={(e) => setDescription(e.target.value)}
          />
        </div>
      </div>

      {/* Prices & Cost */}
      <div className="form-row">
        <div className="form-group">
          <label className="form-label">Fiyat (TL) *</label>
          <input
            type="number"
            step="0.01"
            className="form-input"
            placeholder="0.00"
            value={price}
            onChange={(e) => setPrice(e.target.value)}
          />
        </div>
        <div className="form-group">
          <label className="form-label">Maliyet (TL)</label>
          <input
            type="number"
            step="0.01"
            className="form-input"
            placeholder="Boş kalırsa %60 hesaplanır"
            value={costPrice}
            onChange={(e) => setCostPrice(e.target.value)}
          />
        </div>
      </div>

      <div className="form-row">
        <div className="form-group">
          <label className="form-label">İndirimli Fiyat (TL)</label>
          <input
            type="number"
            step="0.01"
            className="form-input"
            placeholder="İndirim yoksa boş bırakın"
            value={discountPrice}
            onChange={(e) => setDiscountPrice(e.target.value)}
          />
        </div>
        <div className="form-group">
          <label className="form-label">Stok Adedi</label>
          <input
            type="number"
            className="form-input"
            value={stockQuantity}
            onChange={(e) => setStockQuantity(e.target.value)}
          />
        </div>
      </div>

      {/* Restrictions */}
      <div className="form-row" style={{ marginTop: '4px', marginBottom: '16px', gap: '24px' }}>
        <label style={{ display: 'flex', alignItems: 'center', gap: '8px', cursor: 'pointer', fontSize: '13px', fontWeight: '600', color: 'var(--text-primary)' }}>
          <input
            type="checkbox"
            checked={requiresAgeCheck}
            onChange={(e) => setRequiresAgeCheck(e.target.checked)}
            style={{ width: '16px', height: '16px', accentColor: 'var(--primary)' }}
          />
          <span>Yaş Sınırı Kontrolü (18+)</span>
        </label>
        <label style={{ display: 'flex', alignItems: 'center', gap: '8px', cursor: 'pointer', fontSize: '13px', fontWeight: '600', color: 'var(--text-primary)' }}>
          <input
            type="checkbox"
            checked={hasSecurityTag}
            onChange={(e) => setHasSecurityTag(e.target.checked)}
            style={{ width: '16px', height: '16px', accentColor: 'var(--primary)' }}
          />
          <span>Güvenlik Alarmı var</span>
        </label>
      </div>

      {/* Aisle Placement */}
      <div className="form-row">
        <div className="form-group">
          <label className="form-label">Reyon Konumu (TR)</label>
          <input
            type="text"
            className="form-input"
            placeholder="Örn: Reyon 3 - İçecekler"
            value={turkishAisle}
            onChange={(e) => setTurkishAisle(e.target.value)}
          />
        </div>
        <div className="form-group">
          <label className="form-label">Aisle Placement (EN)</label>
          <input
            type="text"
            className="form-input"
            placeholder="Örn: Aisle 3 - Drinks"
            value={aisle}
            onChange={(e) => setAisle(e.target.value)}
          />
        </div>
      </div>

      {/* Aisle Coordinates */}
      <div className="form-row">
        <div className="form-group">
          <label className="form-label">Reyon Koordinatı X (Yatay)</label>
          <input
            type="number"
            className="form-input"
            placeholder="X (0-9)"
            value={aisleX}
            onChange={(e) => setAisleX(e.target.value)}
          />
        </div>
        <div className="form-group">
          <label className="form-label">Reyon Koordinatı Y (Dikey)</label>
          <input
            type="number"
            className="form-input"
            placeholder="Y (0-9)"
            value={aisleY}
            onChange={(e) => setAisleY(e.target.value)}
          />
        </div>
      </div>

      {/* Image URL */}
      <div className="form-group">
        <label className="form-label">Görsel URL</label>
        <input
          type="text"
          className="form-input"
          placeholder="https://gorsellink.com/resim.jpg"
          value={imageUrl}
          onChange={(e) => setImageUrl(e.target.value)}
        />
      </div>
    </>
  );
}
