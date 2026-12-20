import React from 'react';
import { X } from 'lucide-react';

export default function MapEditorModal({
  mapEditorOpen,
  setMapEditorOpen,
  activeStoreForMap,
  grid,
  brush,
  setBrush,
  handleCellClick,
  handleSaveMap
}) {
  if (!mapEditorOpen || !grid) return null;

  return (
    <div className="modal-overlay">
      <div className="modal-content" style={{ maxWidth: '480px' }}>
        <div className="modal-header">
          <h3 className="modal-title">{activeStoreForMap?.name} - Harita Yerleşim Tasarımı</h3>
          <button type="button" onClick={() => setMapEditorOpen(false)} data-modal-close aria-label="Kapat" style={{ border: 'none', background: 'transparent', cursor: 'pointer', color: 'var(--text-muted)' }}>
            <X size={20} />
          </button>
        </div>
        
        <div className="modal-body">
          {/* Brush Selector Buttons */}
          <div style={{ display: 'flex', gap: '10px', justifyContent: 'center', marginBottom: '20px' }}>
            <button 
              type="button" 
              className={`btn ${brush === 1 ? 'btn-primary' : 'btn-secondary'}`}
              onClick={() => setBrush(1)}
              style={{ gap: '6px', fontSize: '12px', padding: '8px 12px' }}
            >
              <span style={{ display: 'inline-block', width: '12px', height: '12px', borderRadius: '4px', backgroundColor: '#64748b' }}></span>
              Raf (Engel)
            </button>
            <button 
              type="button" 
              className={`btn ${brush === 3 ? 'btn-primary' : 'btn-secondary'}`}
              onClick={() => setBrush(3)}
              style={{ gap: '6px', fontSize: '12px', padding: '8px 12px' }}
            >
              <span style={{ display: 'inline-block', width: '12px', height: '12px', borderRadius: '4px', backgroundColor: 'var(--secondary)' }}></span>
              Giriş
            </button>
            <button 
              type="button" 
              className={`btn ${brush === 2 ? 'btn-primary' : 'btn-secondary'}`}
              onClick={() => setBrush(2)}
              style={{ gap: '6px', fontSize: '12px', padding: '8px 12px' }}
            >
              <span style={{ display: 'inline-block', width: '12px', height: '12px', borderRadius: '4px', backgroundColor: 'var(--success)' }}></span>
              Kasa (Çıkış)
            </button>
            <button 
              type="button" 
              className={`btn ${brush === 0 ? 'btn-primary' : 'btn-secondary'}`}
              onClick={() => setBrush(0)}
              style={{ gap: '6px', fontSize: '12px', padding: '8px 12px' }}
            >
              <span style={{ display: 'inline-block', width: '12px', height: '12px', borderRadius: '4px', border: '1px solid var(--border-color)', backgroundColor: 'transparent' }}></span>
              Yol (Temizle)
            </button>
          </div>

          {/* Dynamic Grid Tuvali */}
          <div style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(10, 1fr)',
            gap: '4px',
            width: '100%',
            aspectRatio: '1',
            padding: '10px',
            backgroundColor: 'var(--bg-primary)',
            borderRadius: 'var(--radius)',
            border: '1px solid var(--border-color)',
            boxShadow: 'inset 0 1px 2px rgba(15, 23, 42, 0.04)'
          }}>
            {grid.map((row, y) => 
              row.map((cell, x) => {
                let cellBg = 'var(--bg-card)';
                if (cell === 1) cellBg = '#64748b'; // obstacle shelf
                if (cell === 2) cellBg = 'var(--success)'; // exit
                if (cell === 3) cellBg = 'var(--secondary)'; // entry
                
                return (
                  <div 
                    key={`${y}-${x}`}
                    onClick={() => handleCellClick(x, y)}
                    style={{
                      backgroundColor: cellBg,
                      borderRadius: '4px',
                      cursor: 'pointer',
                      border: '1px solid var(--border-color)',
                      transition: 'background-color 0.2s',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      fontSize: '9px',
                      color: '#fff',
                      fontWeight: 'bold',
                      userSelect: 'none'
                    }}
                  >
                    {cell === 3 && 'G'}
                    {cell === 2 && 'K'}
                  </div>
                );
              })
            )}
          </div>
          <div style={{ fontSize: '11px', color: 'var(--text-muted)', textAlign: 'center', marginTop: '12px' }}>
            * Izgaradaki kutulara tıklayarak fırçanıza göre konumu güncelleyin. (G: Giriş, K: Kasa/Çıkış, Gri: Raf)
          </div>
        </div>
        
        <div className="modal-footer">
          <button type="button" className="btn btn-secondary" onClick={() => setMapEditorOpen(false)}>
            Vazgeç
          </button>
          <button type="button" className="btn btn-primary" onClick={handleSaveMap}>
            Haritayı Kaydet
          </button>
        </div>
      </div>
    </div>
  );
}
