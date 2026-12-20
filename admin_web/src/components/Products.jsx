import React, { useEffect, useRef, useState } from 'react';
import { collection, deleteDoc, doc, onSnapshot, updateDoc } from 'firebase/firestore';
import { db } from '../firebase';
import {
  commitBulkWrites,
  logAdminAction,
  saveProductAction,
} from '../services/adminService';
import ProductTable from './products/ProductTable';
import ProductModal from './products/ProductModal';
import CsvImportModal from './common/CsvImportModal';
import { downloadCsv, toCsv } from '../utils/csv';
import { normalizeImageUrl } from '../utils/imageUrl';
import { AlertTriangle, SlidersHorizontal, X } from 'lucide-react';

const PRODUCT_COLUMNS = [
  { key: 'id', label: 'id', example: 'prod_1001' },
  { key: 'barcode', label: 'barcode', required: true, example: '8690000000012' },
  { key: 'name', label: 'name', required: true, example: 'Cola 330 ml' },
  { key: 'turkishName', label: 'turkishName', required: true, example: 'Kola 330 ml' },
  { key: 'category', label: 'category', example: 'Beverages' },
  { key: 'turkishCategory', label: 'turkishCategory', example: 'İçecek' },
  { key: 'price', label: 'price', required: true, type: 'number', min: 0, example: '24.90' },
  { key: 'costPrice', label: 'costPrice', type: 'number', min: 0, example: '18.00' },
  { key: 'discountPrice', label: 'discountPrice', type: 'number', min: 0, example: '' },
  { key: 'stockQuantity', label: 'stockQuantity', type: 'number', min: 0, example: '120' },
  { key: 'imageUrl', label: 'imageUrl', example: '' },
  { key: 'description', label: 'description', example: '' },
  { key: 'turkishDescription', label: 'turkishDescription', example: '' },
  { key: 'requiresAgeCheck', label: 'requiresAgeCheck', type: 'boolean', example: 'false' },
  { key: 'hasSecurityTag', label: 'hasSecurityTag', type: 'boolean', example: 'false' },
];

const roundMoney = (value) => Math.round(Number(value || 0) * 100) / 100;

export default function Products({ userRole, selectedStoreId }) {
  const [products, setProducts] = useState([]);
  const [inventory, setInventory] = useState({});
  const [loading, setLoading] = useState(true);
  const [filterConflicts, setFilterConflicts] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');

  // Modal states
  const [modalOpen, setModalOpen] = useState(false);
  const [editingProduct, setEditingProduct] = useState(null);

  // Toplu işlem ve CSV durumları
  const [selectedIds, setSelectedIds] = useState(new Set());
  const [bulkEditOpen, setBulkEditOpen] = useState(false);
  const [bulkStockMode, setBulkStockMode] = useState('none');
  const [bulkStockValue, setBulkStockValue] = useState('');
  const [bulkPriceMode, setBulkPriceMode] = useState('none');
  const [bulkPriceValue, setBulkPriceValue] = useState('');
  const [importOpen, setImportOpen] = useState(false);
  const [isImporting, setIsImporting] = useState(false);

  // ESL Webhook simulation toast state
  const [eslToast, setEslToast] = useState(null);
  const eslTimeoutRef = useRef(null);

  useEffect(() => {
    return () => {
      if (eslTimeoutRef.current) clearTimeout(eslTimeoutRef.current);
    };
  }, []);

  const isStaff = userRole === 'staff';

  const handleResolveConflict = async (product, newStock) => {
    if (isStaff) return;
    try {
      const parsedStock = parseInt(newStock);
      if (isNaN(parsedStock) || parsedStock < 0) {
        alert("Lütfen geçerli bir stok adedi girin (0 veya daha büyük).");
        return;
      }
      if (selectedStoreId) {
        await updateDoc(doc(db, 'stores', selectedStoreId, 'inventory', product.id), {
          stockQuantity: parsedStock
        });
      }
    } catch (err) {
      console.error("Error resolving conflict:", err);
      alert("Çakışma çözülürken hata oluştu: " + err.message);
    }
  };

  useEffect(() => {
    // 1. Listen to global products catalog
    const unsubscribeProducts = onSnapshot(collection(db, 'products'), (snapshot) => {
      const list = [];
      snapshot.forEach((doc) => {
        list.push({ id: doc.id, ...doc.data() });
      });
      setProducts(list);
    }, (error) => {
      console.error("Error reading global products:", error);
    });

    return () => unsubscribeProducts();
  }, []);

  useEffect(() => {
    if (!selectedStoreId) return;

    // 2. Listen to store specific inventory
    setLoading(true);
    const inventoryRef = collection(db, 'stores', selectedStoreId, 'inventory');
    const unsubscribeInventory = onSnapshot(inventoryRef, (snapshot) => {
      const map = {};
      snapshot.forEach((doc) => {
        map[doc.id] = doc.data();
      });
      setInventory(map);
      setLoading(false);
    }, (error) => {
      console.error("Error reading store inventory:", error);
      setLoading(false);
    });

    return () => unsubscribeInventory();
  }, [selectedStoreId]);

  // Şube değişince önceki seçimleri temizle.
  useEffect(() => {
    setSelectedIds(new Set());
  }, [selectedStoreId]);

  const openAddModal = () => {
    if (isStaff) return;
    setEditingProduct(null);
    setModalOpen(true);
  };

  const openEditModal = (p) => {
    if (isStaff) return;
    setEditingProduct(p);
    setModalOpen(true);
  };

  const handleSaveProduct = async (productData) => {
    if (isStaff) return;
    const id = editingProduct ? editingProduct.id : `prod_${Date.now()}`;

    // Split the data:
    // General details go to global /products
    const globalData = {
      id,
      barcode: productData.barcode,
      name: productData.name,
      turkishName: productData.turkishName,
      description: productData.description,
      turkishDescription: productData.turkishDescription,
      imageUrl: normalizeImageUrl(productData.imageUrl),
      category: productData.category,
      turkishCategory: productData.turkishCategory,
      price: productData.price,
      costPrice: productData.costPrice,
      discountPrice: productData.discountPrice,
      stockQuantity: productData.stockQuantity,
      aisleX: productData.aisleX,
      aisleY: productData.aisleY,
      requiresAgeCheck: productData.requiresAgeCheck || false,
      hasSecurityTag: productData.hasSecurityTag || false
    };

    // Şubeye özel stok/fiyat alanları saveProductAction içinde storeId ile birlikte yazılır.
    const isPriceChanged = !editingProduct ||
      editingProduct.price !== productData.price ||
      editingProduct.discountPrice !== productData.discountPrice;

    try {
      await saveProductAction({ productData: globalData, storeId: selectedStoreId });
      setModalOpen(false);

      if (isPriceChanged) {
        const oldPrice = editingProduct ? (editingProduct.discountPrice || editingProduct.price) : 0.0;
        const newPrice = productData.discountPrice || productData.price;

        setEslToast({
          message: `Dijital Etiket (ESL) Güncellendi: ${productData.turkishName} (${oldPrice.toFixed(2)} TL ➔ ${newPrice.toFixed(2)} TL)`
        });
        if (eslTimeoutRef.current) clearTimeout(eslTimeoutRef.current);
        eslTimeoutRef.current = setTimeout(() => setEslToast(null), 4000);
      }
    } catch (err) {
      console.error("Error saving product:", err);
      alert('Ürün veritabanına kaydedilirken hata oluştu: ' + err.message);
    }
  };

  const handleDeleteProduct = async (p) => {
    if (isStaff) return;

    if (!p.isAssigned) {
      if (window.confirm(`"${p.turkishName}" ürünü bu şubede zaten tanımlı değil. Bu ürünü sistemden ve tüm şubelerden tamamen SİLMEK istiyor musunuz?`)) {
        try {
          await deleteDoc(doc(db, 'products', p.id));
          await logAdminAction({
            action: 'PRODUCT_DELETED',
            targetId: p.id,
            details: { name: p.turkishName, barcode: p.barcode, scope: 'global' },
          });
        } catch (err) {
          console.error("Error deleting global product:", err);
          alert('Ürün silinirken hata oluştu!');
        }
      }
      return;
    }

    const deleteOption = window.prompt(
      `"${p.turkishName}" ürününü silme seçenekleri:\n\n` +
      `1 - Sadece bu şubenin envanterinden kaldır (Ürün silinmez, diğer şubelerde kalır).\n` +
      `2 - Sistemden ve tüm şubelerden tamamen sil.\n\n` +
      `Lütfen seçiminizi yazın (1 veya 2):`,
      "1"
    );

    if (deleteOption === "1") {
      try {
        await deleteDoc(doc(db, 'stores', selectedStoreId, 'inventory', p.id));
        await logAdminAction({
          action: 'PRODUCT_DELETED',
          targetId: p.id,
          details: { name: p.turkishName, barcode: p.barcode, scope: 'store', storeId: selectedStoreId },
        });
      } catch (err) {
        console.error("Error deallocating product:", err);
        alert('İşlem başarısız!');
      }
    } else if (deleteOption === "2") {
      try {
        await deleteDoc(doc(db, 'products', p.id));
        await deleteDoc(doc(db, 'stores', selectedStoreId, 'inventory', p.id));
        await logAdminAction({
          action: 'PRODUCT_DELETED',
          targetId: p.id,
          details: { name: p.turkishName, barcode: p.barcode, scope: 'global' },
        });
      } catch (err) {
        console.error("Error deleting global product:", err);
        alert('İşlem başarısız!');
      }
    }
  };

  const mergedProducts = products
    .map((p) => {
      const storeDetails = inventory[p.id];
      const isAssigned = storeDetails !== undefined;
      return {
        ...p,
        isAssigned,
        price: isAssigned ? storeDetails.price : p.price || 0.0,
        costPrice: isAssigned ? storeDetails.costPrice : p.costPrice || 0.0,
        discountPrice: isAssigned ? storeDetails.discountPrice : p.discountPrice || null,
        stockQuantity: isAssigned ? storeDetails.stockQuantity : 0,
        aisle: isAssigned ? storeDetails.aisle : '',
        turkishAisle: isAssigned ? storeDetails.turkishAisle : '',
        aisleX: isAssigned && storeDetails.aisleX !== undefined ? storeDetails.aisleX : p.aisleX,
        aisleY: isAssigned && storeDetails.aisleY !== undefined ? storeDetails.aisleY : p.aisleY
      };
    })
    .filter((p) => p.isAssigned);

  const conflictCount = mergedProducts.filter(p => p.stockQuantity < 0).length;

  const filteredProducts = mergedProducts.filter((p) => {
    if (filterConflicts && p.stockQuantity >= 0) return false;
    const q = searchQuery.toLowerCase();
    return (
      (p.turkishName || '').toLowerCase().includes(q) ||
      (p.name || '').toLowerCase().includes(q) ||
      (p.barcode || '').includes(q) ||
      (p.turkishCategory || '').toLowerCase().includes(q) ||
      (p.turkishAisle || '').toLowerCase().includes(q)
    );
  });

  const toggleSelect = (id) => {
    setSelectedIds((previous) => {
      const next = new Set(previous);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  };

  const toggleSelectAll = (ids) => {
    setSelectedIds((previous) => {
      const allSelected = ids.length > 0 && ids.every((id) => previous.has(id));
      const next = new Set(previous);
      if (allSelected) ids.forEach((id) => next.delete(id));
      else ids.forEach((id) => next.add(id));
      return next;
    });
  };

  const handleExportCsv = () => {
    if (filteredProducts.length === 0) {
      alert('Dışa aktarılacak ürün bulunamadı.');
      return;
    }

    const rows = filteredProducts.map((product) => ({
      ...product,
      discountPrice: product.discountPrice ?? '',
      requiresAgeCheck: product.requiresAgeCheck ? 'true' : 'false',
      hasSecurityTag: product.hasSecurityTag ? 'true' : 'false',
    }));

    downloadCsv(
      `urunler-${new Date().toISOString().slice(0, 10)}.csv`,
      toCsv(rows, PRODUCT_COLUMNS)
    );

    logAdminAction({
      action: 'PRODUCTS_EXPORTED',
      targetId: selectedStoreId || 'global',
      details: { count: rows.length, query: searchQuery || '', storeId: selectedStoreId || 'global' },
    });
  };

  const handleImportProducts = async (records) => {
    if (isStaff) return;
    setIsImporting(true);

    try {
      const operations = [];
      const timestamp = Date.now();
      const now = new Date();

      records.forEach((row, index) => {
        const id = row.id ? String(row.id).trim() : `prod_${timestamp}_${index}`;
        const price = Number(row.price || 0);
        const costPrice = Number(row.costPrice || 0);
        const discountPrice =
          row.discountPrice === '' || row.discountPrice === undefined
            ? null
            : Number(row.discountPrice);
        const stockQuantity = Number(row.stockQuantity || 0);

        const globalData = {
          id,
          barcode: String(row.barcode).trim(),
          name: String(row.name).trim(),
          turkishName: String(row.turkishName).trim(),
          description: row.description || '',
          turkishDescription: row.turkishDescription || '',
          imageUrl: normalizeImageUrl(row.imageUrl),
          category: row.category || 'General',
          turkishCategory: row.turkishCategory || 'Genel',
          price,
          costPrice,
          discountPrice,
          stockQuantity,
          requiresAgeCheck: Boolean(row.requiresAgeCheck),
          hasSecurityTag: Boolean(row.hasSecurityTag),
          updatedAt: now,
        };

        operations.push({
          ref: doc(db, 'products', id),
          data: globalData,
          merge: true,
        });

        if (selectedStoreId) {
          operations.push({
            ref: doc(db, 'stores', selectedStoreId, 'inventory', id),
            data: {
              price,
              costPrice,
              discountPrice,
              stockQuantity,
              updatedAt: now,
            },
            merge: true,
          });
        }
      });

      await commitBulkWrites(operations);
      await logAdminAction({
        action: 'PRODUCTS_IMPORTED',
        targetId: selectedStoreId || 'global',
        details: { count: records.length, storeId: selectedStoreId || 'global' },
      });

      setImportOpen(false);
      setSelectedIds(new Set());
      alert(`${records.length} ürün başarıyla içe aktarıldı.`);
    } catch (err) {
      console.error('Error importing products:', err);
      alert('Ürünler içe aktarılırken hata oluştu: ' + err.message);
    } finally {
      setIsImporting(false);
    }
  };

  const openBulkEdit = () => {
    if (isStaff) return;
    setBulkStockMode('none');
    setBulkStockValue('');
    setBulkPriceMode('none');
    setBulkPriceValue('');
    setBulkEditOpen(true);
  };

  const handleApplyBulkEdit = async () => {
    if (isStaff) return;

    if (bulkStockMode === 'none' && bulkPriceMode === 'none') {
      alert('Lütfen en az bir alan için toplu güncelleme seçin.');
      return;
    }

    const stockValue = Number(bulkStockValue);
    const priceValue = Number(bulkPriceValue);

    if (bulkStockMode !== 'none' && (!Number.isFinite(stockValue) || stockValue < 0)) {
      alert('Geçerli bir stok değeri girin (0 veya daha büyük).');
      return;
    }

    if (bulkPriceMode !== 'none' && (!Number.isFinite(priceValue) || priceValue < 0)) {
      alert('Geçerli bir fiyat/değişim değeri girin.');
      return;
    }

    const selectedProducts = mergedProducts.filter((product) => selectedIds.has(product.id));
    if (selectedProducts.length === 0) {
      alert('Güncellenecek ürün bulunamadı.');
      return;
    }

    const operations = [];
    const now = new Date();

    selectedProducts.forEach((product) => {
      const inventoryUpdates = { updatedAt: now };
      const globalUpdates = { updatedAt: now };
      let priceChanged = false;

      if (bulkStockMode === 'set') {
        inventoryUpdates.stockQuantity = Math.max(0, Math.round(stockValue));
      } else if (bulkStockMode === 'increase') {
        inventoryUpdates.stockQuantity = Math.max(0, Number(product.stockQuantity || 0) + Math.round(stockValue));
      } else if (bulkStockMode === 'decrease') {
        inventoryUpdates.stockQuantity = Math.max(0, Number(product.stockQuantity || 0) - Math.round(stockValue));
      }

      if (bulkPriceMode === 'set') {
        inventoryUpdates.price = roundMoney(priceValue);
        globalUpdates.price = roundMoney(priceValue);
        priceChanged = true;
      } else if (bulkPriceMode === 'increasePercent') {
        inventoryUpdates.price = roundMoney(product.price * (1 + priceValue / 100));
        globalUpdates.price = inventoryUpdates.price;
        priceChanged = true;
      } else if (bulkPriceMode === 'decreasePercent') {
        inventoryUpdates.price = roundMoney(product.price * (1 - priceValue / 100));
        globalUpdates.price = inventoryUpdates.price;
        priceChanged = true;
      }

      if (selectedStoreId) {
        operations.push({
          ref: doc(db, 'stores', selectedStoreId, 'inventory', product.id),
          data: inventoryUpdates,
          merge: true,
        });
      }

      if (priceChanged) {
        operations.push({
          ref: doc(db, 'products', product.id),
          data: globalUpdates,
          merge: true,
        });
      }
    });

    try {
      await commitBulkWrites(operations);
      await logAdminAction({
        action: 'PRODUCTS_BULK_UPDATED',
        targetId: selectedStoreId || 'global',
        details: {
          count: selectedProducts.length,
          stockMode: bulkStockMode,
          stockValue: bulkStockMode === 'none' ? null : stockValue,
          priceMode: bulkPriceMode,
          priceValue: bulkPriceMode === 'none' ? null : priceValue,
          storeId: selectedStoreId || 'global',
        },
      });

      setBulkEditOpen(false);
      setSelectedIds(new Set());
    } catch (err) {
      console.error('Error applying bulk product update:', err);
      alert('Toplu güncelleme sırasında hata oluştu: ' + err.message);
    }
  };

  const handleBulkDelete = async () => {
    if (isStaff) return;
    if (selectedIds.size === 0) return;

    if (!window.confirm(`${selectedIds.size} ürünü bu şubenin envanterinden kaldırmak istediğinize emin misiniz?`)) {
      return;
    }

    let deleteGlobal = false;
    if (userRole === 'admin') {
      deleteGlobal = window.confirm(
        'Seçili ürünler global katalogdan ve tüm şubelerden de silinsin mi?\n\n' +
        'Tamam: Global katalogdan da sil.\nİptal: Yalnızca bu şubeden kaldır.'
      );
    }

    const operations = [];
    selectedIds.forEach((id) => {
      if (selectedStoreId) {
        operations.push({
          ref: doc(db, 'stores', selectedStoreId, 'inventory', id),
          type: 'delete',
        });
      }
      if (deleteGlobal) {
        operations.push({ ref: doc(db, 'products', id), type: 'delete' });
      }
    });

    try {
      await commitBulkWrites(operations);
      await logAdminAction({
        action: 'PRODUCTS_BULK_DELETED',
        targetId: selectedStoreId || 'global',
        details: {
          count: selectedIds.size,
          scope: deleteGlobal ? 'global' : 'store',
          storeId: selectedStoreId || 'global',
        },
      });
      setSelectedIds(new Set());
    } catch (err) {
      console.error('Error bulk deleting products:', err);
      alert('Toplu silme sırasında hata oluştu: ' + err.message);
    }
  };

  if (loading) {
    return (
      <div style={{ display: 'flex', flexGrow: 1, alignItems: 'center', justifyContent: 'center' }}>
        <div style={{ width: '40px', height: '40px', border: '4px solid var(--border-color)', borderTopColor: 'var(--primary)', borderRadius: '50%', animation: 'spin 1s linear infinite' }}></div>
      </div>
    );
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>

      {conflictCount > 0 && (
        <div className="card" style={{
          backgroundColor: 'var(--danger-light)',
          borderColor: 'rgba(220, 38, 38, 0.3)',
          padding: '14px 16px',
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'center',
          flexWrap: 'wrap',
          gap: '12px'
        }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', color: 'var(--danger)', fontWeight: '600', fontSize: '13px' }}>
            <AlertTriangle size={18} />
            <span>Dikkat: {conflictCount} adet ürünün stok miktarı çevrimdışı çakışma nedeniyle negatif değere düşmüştür!</span>
          </div>
          <button
            type="button"
            className={`btn ${filterConflicts ? 'btn-secondary' : 'btn-danger'}`}
            onClick={() => setFilterConflicts(!filterConflicts)}
          >
            {filterConflicts ? 'Tüm Ürünleri Göster' : 'Sadece Çakışmaları Göster'}
          </button>
        </div>
      )}

      <ProductTable
        filteredProducts={filteredProducts}
        searchQuery={searchQuery}
        setSearchQuery={setSearchQuery}
        openAddModal={openAddModal}
        openEditModal={openEditModal}
        handleDeleteProduct={handleDeleteProduct}
        handleResolveConflict={handleResolveConflict}
        isStaff={isStaff}
        selectedIds={selectedIds}
        onToggleSelect={toggleSelect}
        onToggleSelectAll={toggleSelectAll}
        onClearSelection={() => setSelectedIds(new Set())}
        onExportCsv={handleExportCsv}
        onOpenImport={() => setImportOpen(true)}
        onOpenBulkEdit={openBulkEdit}
        onBulkDelete={handleBulkDelete}
      />

      {modalOpen && (
        <ProductModal
          editingProduct={editingProduct}
          onClose={() => setModalOpen(false)}
          onSave={handleSaveProduct}
          selectedStoreId={selectedStoreId}
        />
      )}

      {bulkEditOpen && (
        <div className="modal-overlay">
          <div className="modal-content" style={{ maxWidth: '440px' }}>
            <div className="modal-header">
              <div>
                <h3 className="modal-title">Toplu Ürün Güncelleme</h3>
                <p className="card-subtitle">{selectedIds.size} ürün seçildi</p>
              </div>
              <button
                type="button"
                className="modal-close-btn"
                onClick={() => setBulkEditOpen(false)}
                data-modal-close
                aria-label="Kapat"
              >
                <X size={20} />
              </button>
            </div>

            <div className="modal-body">
              <div className="alert alert-info">
                <SlidersHorizontal size={16} />
                <span>
                  Yalnızca doldurduğunuz alanlar uygulanır. Fiyat değişiklikleri şube
                  envanteri ve global ürün kataloğu ile senkronize edilir.
                </span>
              </div>

              <div className="form-group">
                <label className="form-label">Stok Güncellemesi</label>
                <div className="form-row">
                  <select
                    className="form-input"
                    value={bulkStockMode}
                    onChange={(event) => setBulkStockMode(event.target.value)}
                  >
                    <option value="none">Değiştirme</option>
                    <option value="set">Yeni değer ata</option>
                    <option value="increase">Artır</option>
                    <option value="decrease">Azalt</option>
                  </select>
                  <input
                    type="number"
                    className="form-input"
                    placeholder="Adet"
                    min="0"
                    value={bulkStockValue}
                    onChange={(event) => setBulkStockValue(event.target.value)}
                    disabled={bulkStockMode === 'none'}
                  />
                </div>
              </div>

              <div className="form-group">
                <label className="form-label">Fiyat Güncellemesi</label>
                <div className="form-row">
                  <select
                    className="form-input"
                    value={bulkPriceMode}
                    onChange={(event) => setBulkPriceMode(event.target.value)}
                  >
                    <option value="none">Değiştirme</option>
                    <option value="set">Yeni fiyat ata (TL)</option>
                    <option value="increasePercent">Yüzde artır (%)</option>
                    <option value="decreasePercent">Yüzde azalt (%)</option>
                  </select>
                  <input
                    type="number"
                    className="form-input"
                    placeholder={bulkPriceMode === 'set' ? 'TL' : '%'}
                    min="0"
                    step="0.01"
                    value={bulkPriceValue}
                    onChange={(event) => setBulkPriceValue(event.target.value)}
                    disabled={bulkPriceMode === 'none'}
                  />
                </div>
              </div>
            </div>

            <div className="modal-footer">
              <button type="button" className="btn btn-secondary" onClick={() => setBulkEditOpen(false)}>
                İptal
              </button>
              <button type="button" className="btn btn-primary" onClick={handleApplyBulkEdit}>
                {selectedIds.size} ürüne uygula
              </button>
            </div>
          </div>
        </div>
      )}

      {importOpen && (
        <CsvImportModal
          title="Ürünleri CSV ile İçe Aktar"
          description="Barkod, ürün adı ve fiyat zorunludur. Mevcut ID'ler güncellenir, yeni ID'ler oluşturulur."
          columns={PRODUCT_COLUMNS}
          uniqueKey="barcode"
          onClose={() => setImportOpen(false)}
          onConfirm={handleImportProducts}
          isProcessing={isImporting}
        />
      )}

      {eslToast && (
        <div style={{
          position: 'fixed',
          bottom: '24px',
          right: '24px',
          zIndex: 9999,
          backgroundColor: 'var(--primary)',
          color: '#ffffff',
          padding: '14px 18px',
          borderRadius: 'var(--radius)',
          boxShadow: '0 12px 24px -12px rgba(15, 23, 42, 0.35)',
          display: 'flex',
          alignItems: 'center',
          gap: '12px',
          border: '1px solid var(--primary-hover)',
          animation: 'slideIn 0.2s ease'
        }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', width: '24px', height: '24px', backgroundColor: 'var(--primary-hover)', borderRadius: '50%', fontSize: '14px' }}>
            ⚡
          </div>
          <div style={{ display: 'flex', flexDirection: 'column' }}>
            <span style={{ fontSize: '13px', fontWeight: 600 }}>ESL Etiketi Güncellendi (Webhook)</span>
            <span style={{ fontSize: '12px', opacity: 0.9 }}>{eslToast.message}</span>
          </div>
          <button onClick={() => setEslToast(null)} style={{ background: 'transparent', border: 'none', color: '#ffffff', cursor: 'pointer', fontWeight: 'bold', marginLeft: '12px' }}>
            ✕
          </button>
        </div>
      )}

    </div>
  );
}
