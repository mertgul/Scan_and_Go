import React, { useState, useEffect } from 'react';
import { collection, onSnapshot, doc, setDoc, deleteDoc } from 'firebase/firestore';
import { db } from '../firebase';
import { saveStoreAction } from '../services/adminService';
import StoreTable from './stores/StoreTable';
import StoreModal from './stores/StoreModal';
import MapEditorModal from './stores/MapEditorModal';
import { Search } from 'lucide-react';

export default function Stores({ userRole }) {
  const [stores, setStores] = useState([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState('');
  
  // Modal & form states
  const [modalOpen, setModalOpen] = useState(false);
  const [editingStore, setEditingStore] = useState(null);
  const [name, setName] = useState('');
  const [address, setAddress] = useState('');
  const [latitude, setLatitude] = useState('');
  const [longitude, setLongitude] = useState('');
  const [radiusInMeters, setRadiusInMeters] = useState(50);
  const [errorMsg, setErrorMsg] = useState('');

  // Map editor states
  const [mapEditorOpen, setMapEditorOpen] = useState(false);
  const [activeStoreForMap, setActiveStoreForMap] = useState(null);
  const [grid, setGrid] = useState(null);
  const [brush, setBrush] = useState(1);

  const openMapEditor = (s) => {
    setActiveStoreForMap(s);
    const defaultGrid = s.mapLayout || [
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
    ];
    setGrid(defaultGrid.map(row => [...row]));
    setBrush(1);
    setMapEditorOpen(true);
  };

  const handleSaveMap = async () => {
    if (isStaff) return;
    if (!activeStoreForMap) return;
    try {
      await saveStoreAction({
        storeData: {
          ...activeStoreForMap,
          mapLayout: grid,
        }
      });
      setMapEditorOpen(false);
    } catch (err) {
      console.error("Error saving store mapLayout:", err);
      alert("Harita kaydedilirken hata oluştu: " + err.message);
    }
  };

  const handleCellClick = (x, y) => {
    if (!grid) return;
    const newGrid = grid.map(row => [...row]);
    newGrid[y][x] = brush;
    setGrid(newGrid);
  };

  const isStaff = userRole === 'staff';

  useEffect(() => {
    const unsubscribe = onSnapshot(collection(db, 'stores'), (snapshot) => {
      const list = [];
      snapshot.forEach((doc) => {
        list.push({ id: doc.id, ...doc.data() });
      });
      
      if (list.length === 0 && !isStaff) {
        seedDefaultStores();
      } else {
        setStores(list);
        setLoading(false);
      }
    }, (error) => {
      console.error("Error reading stores:", error);
      setLoading(false);
    });

    return () => unsubscribe();
  }, [isStaff]);

  const seedDefaultStores = async () => {
    const defaults = [
      {
        id: 'store_kadikoy',
        name: 'Kadıköy Şubesi',
        address: 'Caferağa Mah. Moda Cad. No:12, Kadıköy/İstanbul',
        latitude: 40.9901,
        longitude: 29.0250,
        radiusInMeters: 50.0
      },
      {
        id: 'store_besiktas',
        name: 'Beşiktaş Şubesi',
        address: 'Sinanpaşa Mah. Ihlamurdere Cad. No:45, Beşiktaş/İstanbul',
        latitude: 41.0422,
        longitude: 29.0083,
        radiusInMeters: 50.0
      }
    ];

    try {
      for (const s of defaults) {
        await setDoc(doc(db, 'stores', s.id), s);
      }
    } catch (err) {
      console.error("Error seeding default stores:", err);
    } finally {
      setLoading(false);
    }
  };

  const openAddModal = () => {
    setEditingStore(null);
    setName('');
    setAddress('');
    setLatitude('');
    setLongitude('');
    setRadiusInMeters(50);
    setErrorMsg('');
    setModalOpen(true);
  };

  const openEditModal = (s) => {
    setEditingStore(s);
    setName(s.name || '');
    setAddress(s.address || '');
    setLatitude(s.latitude || '');
    setLongitude(s.longitude || '');
    setRadiusInMeters(s.radiusInMeters || 50);
    setErrorMsg('');
    setModalOpen(true);
  };

  const handleSaveStore = async (e) => {
    e.preventDefault();
    if (isStaff) return;
    if (!name || !latitude || !longitude || !address) {
      setErrorMsg('Lütfen tüm alanları doldurun.');
      return;
    }

    const latVal = parseFloat(latitude);
    const lngVal = parseFloat(longitude);
    const radVal = parseFloat(radiusInMeters);

    if (isNaN(latVal) || isNaN(lngVal) || isNaN(radVal)) {
      setErrorMsg('Koordinatlar ve Geofence yarıçapı sayısal olmalıdır.');
      return;
    }

    const id = editingStore ? editingStore.id : `store_${Date.now()}`;
    const storeData = {
      id,
      name: name.trim(),
      address: address.trim(),
      latitude: latVal,
      longitude: lngVal,
      radiusInMeters: radVal
    };

    try {
      await saveStoreAction({ storeData });
      setModalOpen(false);
    } catch (err) {
      console.error("Error saving store:", err);
      setErrorMsg('Şube kaydedilirken hata oluştu: ' + err.message);
    }
  };

  const handleDeleteStore = async (s) => {
    if (isStaff) return;
    if (window.confirm(`"${s.name}" isimli şubeyi silmek istediğinize emin misiniz?`)) {
      try {
        await deleteDoc(doc(db, 'stores', s.id));
      } catch (err) {
        console.error("Error deleting store:", err);
        alert('Şube silinirken hata oluştu!');
      }
    }
  };

  const filteredStores = stores.filter((store) => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return true;
    return (
      String(store.name || '').toLowerCase().includes(q) ||
      String(store.address || '').toLowerCase().includes(q) ||
      String(store.id || '').toLowerCase().includes(q)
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
      <div className="card filters-bar" style={{ flexWrap: 'wrap' }}>
        <div className="search-input-wrapper">
          <Search size={18} className="search-icon-inside" />
          <input
            type="text"
            className="search-input"
            placeholder="Şube adı, adres veya ID ile arayın..."
            value={searchQuery}
            onChange={(event) => setSearchQuery(event.target.value)}
          />
        </div>
        <button className="btn btn-primary" onClick={openAddModal} disabled={isStaff}>
          Yeni Şube Ekle
        </button>
      </div>

      <StoreTable 
        stores={filteredStores}
        searchQuery={searchQuery}
        openMapEditor={openMapEditor}
        openEditModal={openEditModal}
        handleDeleteStore={handleDeleteStore}
        isStaff={isStaff}
      />

      <StoreModal 
        modalOpen={modalOpen}
        setModalOpen={setModalOpen}
        editingStore={editingStore}
        name={name}
        setName={setName}
        address={address}
        setAddress={setAddress}
        latitude={latitude}
        setLatitude={setLatitude}
        longitude={longitude}
        setLongitude={setLongitude}
        radiusInMeters={radiusInMeters}
        setRadiusInMeters={setRadiusInMeters}
        errorMsg={errorMsg}
        handleSaveStore={handleSaveStore}
      />

      <MapEditorModal 
        mapEditorOpen={mapEditorOpen}
        setMapEditorOpen={setMapEditorOpen}
        activeStoreForMap={activeStoreForMap}
        grid={grid}
        brush={brush}
        setBrush={setBrush}
        handleCellClick={handleCellClick}
        handleSaveMap={handleSaveMap}
      />
    </div>
  );
}
