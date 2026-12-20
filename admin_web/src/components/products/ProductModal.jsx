import React, { useState, useEffect } from 'react';
import { X, Globe, AlertCircle, MapPin } from 'lucide-react';
import { doc, getDoc } from 'firebase/firestore';
import { db } from '../../firebase';
import ProductFormFields from './ProductFormFields';
import { normalizeImageUrl } from '../../utils/imageUrl';
import {
  ApiRateLimiters,
  RateLimitError,
  rateLimitedFetch,
} from '../../utils/rateLimiter';

export default function ProductModal({ editingProduct, onClose, onSave, selectedStoreId }) {
  const [barcode, setBarcode] = useState(editingProduct?.barcode || '');
  const [name, setName] = useState(editingProduct?.name || '');
  const [turkishName, setTurkishName] = useState(editingProduct?.turkishName || '');
  const [description, setDescription] = useState(editingProduct?.description || '');
  const [turkishDescription, setTurkishDescription] = useState(editingProduct?.turkishDescription || '');
  const [price, setPrice] = useState(editingProduct?.price || '');
  const [costPrice, setCostPrice] = useState(editingProduct?.costPrice || '');
  const [discountPrice, setDiscountPrice] = useState(editingProduct?.discountPrice || '');
  const [imageUrl, setImageUrl] = useState(editingProduct?.imageUrl || '');
  const [category, setCategory] = useState(editingProduct?.category || '');
  const [turkishCategory, setTurkishCategory] = useState(editingProduct?.turkishCategory || '');
  const [stockQuantity, setStockQuantity] = useState(editingProduct?.stockQuantity || 10);
  const [aisle, setAisle] = useState(editingProduct?.aisle || '');
  const [turkishAisle, setTurkishAisle] = useState(editingProduct?.turkishAisle || '');
  const [aisleX, setAisleX] = useState(editingProduct?.aisleX !== undefined ? editingProduct.aisleX : '');
  const [aisleY, setAisleY] = useState(editingProduct?.aisleY !== undefined ? editingProduct.aisleY : '');
  
  const [requiresAgeCheck, setRequiresAgeCheck] = useState(editingProduct?.requiresAgeCheck || false);
  const [hasSecurityTag, setHasSecurityTag] = useState(editingProduct?.hasSecurityTag || false);
  const [storeLayout, setStoreLayout] = useState(null);
  const [apiLoading, setApiLoading] = useState(false);
  const [errorMsg, setErrorMsg] = useState('');

  useEffect(() => {
    if (!selectedStoreId) return;
    const fetchLayout = async () => {
      try {
        const storeRef = doc(db, 'stores', selectedStoreId);
        const snap = await getDoc(storeRef);
        if (snap.exists() && snap.data().mapLayout) {
          setStoreLayout(snap.data().mapLayout);
        } else {
          setStoreLayout([
            [3, 0, 1, 1, 0, 1, 1, 0, 0, 2],
            [0, 0, 1, 1, 0, 1, 1, 0, 0, 0],
            [0, 0, 0, 0, 0, 0, 0, 0, 1, 0],
            [1, 1, 0, 1, 1, 0, 1, 1, 1, 0],
            [1, 1, 0, 1, 1, 0, 1, 1, 0, 0],
            [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            [0, 1, 1, 0, 1, 1, 0, 1, 1, 0],
            [0, 1, 1, 0, 1, 1, 0, 1, 1, 0],
            [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
          ]);
        }
      } catch (err) {
        console.error("Error fetching store layout in modal:", err);
      }
    };
    fetchLayout();
  }, [selectedStoreId]);

  const handleQueryBarcode = async () => {
    if (!barcode || barcode.length < 8) {
      setErrorMsg('Lütfen geçerli bir barkod numarası girin (en az 8 haneli).');
      return;
    }
    setApiLoading(true);
    setErrorMsg('');
    try {
      const isLocal = window.location.hostname === 'localhost' || window.location.hostname === '127.0.0.1' || window.location.port !== '';
      const url = isLocal 
        ? `/api-off/api/v2/product/${barcode}.json` 
        : `https://world.openfoodfacts.org/api/v2/product/${barcode}.json`;
      const res = await rateLimitedFetch(ApiRateLimiters.openFoodFacts, url);
      if (res.status === 404) {
        setErrorMsg('Barkod küresel veritabanında bulunamadı! Lütfen bilgileri manuel girin.');
      } else if (res.ok) {
        const data = await res.json();
        if (data.status === 1 && data.product) {
          const p = data.product;
          const apiName = p.product_name || p.product_name_tr || p.product_name_en || '';
          const brands = p.brands || '';
          const apiCategory = p.categories_tags && p.categories_tags.length > 0 ? p.categories_tags[0].replace('en:', '').replace('tr:', '') : 'Atıştırmalık';
          const apiImgUrl = p.image_front_url || p.image_url || '';

          setName(apiName);
          setTurkishName(apiName);
          setDescription(brands ? `Marka: ${brands}` : 'İthal');
          setTurkishDescription(brands ? `Marka: ${brands}` : 'İthal ürün');
          setCategory(apiCategory);
          setTurkishCategory(apiCategory);
          if (apiImgUrl) setImageUrl(normalizeImageUrl(apiImgUrl));
        } else {
          setErrorMsg('Barkod küresel veritabanında bulunamadı! Lütfen bilgileri manuel girin.');
        }
      } else {
        setErrorMsg('Barkod API servisiyle bağlantı kurulamadı.');
      }
    } catch (err) {
      console.error(err);
      if (err instanceof RateLimitError) {
        setErrorMsg(err.message);
      } else {
        setErrorMsg('Barkod sorgulanırken teknik bir hata oluştu.');
      }
    } finally {
      setApiLoading(false);
    }
  };

  const handleSubmit = (e) => {
    e.preventDefault();
    if (!barcode || !name || !turkishName || !price) {
      setErrorMsg('Lütfen zorunlu alanları (Barkod, İsim, Türkçe İsim, Fiyat) doldurun.');
      return;
    }

    const productData = {
      barcode: barcode.trim(),
      name: name.trim(),
      turkishName: turkishName.trim(),
      description: description.trim(),
      turkishDescription: turkishDescription.trim(),
      price: parseFloat(price),
      costPrice: costPrice ? parseFloat(costPrice) : parseFloat(price) * 0.6,
      discountPrice: discountPrice ? parseFloat(discountPrice) : null,
      imageUrl: normalizeImageUrl(imageUrl),
      category: category.trim() || 'General',
      turkishCategory: turkishCategory.trim() || 'Genel',
      stockQuantity: parseInt(stockQuantity) || 0,
      aisle: aisle.trim(),
      turkishAisle: turkishAisle.trim(),
      aisleX: aisleX !== '' ? parseInt(aisleX) : null,
      aisleY: aisleY !== '' ? parseInt(aisleY) : null,
      requiresAgeCheck,
      hasSecurityTag
    };

    onSave(productData);
  };

  return (
    <div className="modal-overlay">
      <div className="modal-content" style={{ maxWidth: '640px' }}>
        <div className="modal-header">
          <h3 className="modal-title">{editingProduct ? 'Ürünü Düzenle' : 'Yeni Ürün Ekle'}</h3>
          <button type="button" onClick={onClose} data-modal-close aria-label="Kapat" style={{ border: 'none', background: 'transparent', cursor: 'pointer', color: 'var(--text-muted)' }}>
            <X size={20} />
          </button>
        </div>
        
        <form onSubmit={handleSubmit}>
          <div className="modal-body">
            {errorMsg && (
              <div className="alert alert-danger">
                <AlertCircle size={16} style={{ flexShrink: 0 }} />
                <span>{errorMsg}</span>
              </div>
            )}

            <div className="form-group">
              <label className="form-label">Barkod Numarası *</label>
              <div style={{ display: 'flex', gap: '10px' }}>
                <input
                  type="text"
                  className="form-input"
                  style={{ flexGrow: 1 }}
                  placeholder="Barkodu taratın veya yazın"
                  value={barcode}
                  onChange={(e) => setBarcode(e.target.value)}
                  disabled={!!editingProduct}
                />
                {!editingProduct && (
                  <button type="button" className="btn btn-secondary" onClick={handleQueryBarcode} disabled={apiLoading} style={{ gap: '6px' }}>
                    <Globe size={16} /> {apiLoading ? 'Aranıyor...' : 'API Sorgula'}
                  </button>
                )}
              </div>
            </div>

            <ProductFormFields 
              name={name} setName={setName}
              turkishName={turkishName} setTurkishName={setTurkishName}
              category={category} setCategory={setCategory}
              turkishCategory={turkishCategory} setTurkishCategory={setTurkishCategory}
              description={description} setDescription={setDescription}
              turkishDescription={turkishDescription} setTurkishDescription={setTurkishDescription}
              price={price} setPrice={setPrice}
              costPrice={costPrice} setCostPrice={setCostPrice}
              discountPrice={discountPrice} setDiscountPrice={setDiscountPrice}
              stockQuantity={stockQuantity} setStockQuantity={setStockQuantity}
              requiresAgeCheck={requiresAgeCheck} setRequiresAgeCheck={setRequiresAgeCheck}
              hasSecurityTag={hasSecurityTag} setHasSecurityTag={setHasSecurityTag}
              aisle={aisle} setAisle={setAisle}
              turkishAisle={turkishAisle} setTurkishAisle={setTurkishAisle}
              aisleX={aisleX} setAisleX={setAisleX}
              aisleY={aisleY} setAisleY={setAisleY}
              imageUrl={imageUrl} setImageUrl={setImageUrl}
            />

            {storeLayout && (
              <div className="form-group">
                <label className="form-label" style={{ display: 'flex', alignItems: 'center', gap: '6px', marginTop: '16px' }}>
                  <MapPin size={16} style={{ color: 'var(--primary)' }} />
                  Görsel Konum Seçici (Haritadan Reyon Seçin)
                </label>
                <div style={{
                  display: 'grid',
                  gridTemplateColumns: 'repeat(10, 1fr)',
                  gap: '2px',
                  width: '100%',
                  maxWidth: '220px',
                  aspectRatio: '1',
                  margin: '10px auto',
                  padding: '6px',
                  backgroundColor: 'var(--bg-primary)',
                  borderRadius: '12px',
                  border: '1px solid var(--border-color)'
                }}>
                  {storeLayout.map((row, y) => 
                    row.map((cell, x) => {
                      const isSelected = aisleX === x && aisleY === y;
                      let cellBg = 'var(--bg-card)';
                      if (cell === 1) cellBg = '#64748b';
                      if (cell === 2) cellBg = 'var(--success)';
                      if (cell === 3) cellBg = 'var(--secondary)';
                      if (isSelected) cellBg = 'var(--primary)';
                      return (
                        <div 
                          key={`${y}-${x}`}
                          onClick={() => {
                            setAisleX(x);
                            setAisleY(y);
                          }}
                          style={{
                            backgroundColor: cellBg,
                            borderRadius: '3px',
                            cursor: 'pointer',
                            border: isSelected ? '1.5px solid #fff' : '1px solid var(--border-color)',
                            boxShadow: isSelected ? '0 0 4px var(--primary)' : 'none',
                            display: 'flex',
                            alignItems: 'center',
                            justifyContent: 'center',
                            fontSize: '7px',
                            color: '#fff',
                            fontWeight: 'bold',
                            aspectRatio: '1'
                          }}
                          title={`Konum: (${x}, ${y})`}
                        >
                          {isSelected && '📍'}
                          {!isSelected && cell === 3 && 'G'}
                          {!isSelected && cell === 2 && 'K'}
                        </div>
                      );
                    })
                  )}
                </div>
              </div>
            )}
          </div>
          
          <div className="modal-footer">
            <button type="button" className="btn btn-secondary" onClick={onClose}>
              Kapat
            </button>
            <button type="submit" className="btn btn-primary">
              {editingProduct ? 'Değişiklikleri Kaydet' : 'Ürünü Ekle'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
