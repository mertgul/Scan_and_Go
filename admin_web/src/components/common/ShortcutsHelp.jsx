import React from 'react';
import { Command, X } from 'lucide-react';

const SHORTCUT_GROUPS = [
  {
    title: 'Genel',
    items: [
      { keys: ['/'], description: 'Aktif tablodaki arama alanına odaklan' },
      { keys: ['?'], description: 'Bu kısayol yardımını aç / kapat' },
      { keys: ['Esc'], description: 'Açık modalı veya aramayı kapat' },
    ],
  },
  {
    title: 'Sayfalar',
    items: [
      { keys: ['g', 'p'], description: 'Ürün yönetimi' },
      { keys: ['g', 't'], description: 'İşlem geçmişi' },
      { keys: ['g', 'r'], description: 'İade talepleri' },
      { keys: ['g', 'c'], description: 'Kupon yönetimi' },
      { keys: ['g', 'u'], description: 'Üye yönetimi' },
      { keys: ['g', 's'], description: 'Şube ayarları' },
      { keys: ['g', 'l'], description: 'Ortak listeler' },
      { keys: ['g', 'k'], description: 'Grup sepetleri' },
      { keys: ['g', 'a'], description: 'Erişim kayıtları (yalnızca yönetici)' },
    ],
  },
];

/** Klavye kısayolları yardım modalı. */
export default function ShortcutsHelp({ onClose }) {
  return (
    <div className="modal-overlay" onClick={onClose}>
      <div
        className="modal-content"
        style={{ maxWidth: '560px' }}
        onClick={(event) => event.stopPropagation()}
      >
        <div className="modal-header">
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
            <div className="shortcut-modal-icon">
              <Command size={17} />
            </div>
            <div>
              <h3 className="modal-title">Klavye Kısayolları</h3>
              <p className="card-subtitle">Güç kullanıcılar için hızlı gezinme</p>
            </div>
          </div>
          <button
            type="button"
            className="modal-close-btn"
            onClick={onClose}
            data-modal-close
            aria-label="Kapat"
          >
            <X size={20} />
          </button>
        </div>

        <div className="modal-body">
          {SHORTCUT_GROUPS.map((group) => (
            <div key={group.title}>
              <div className="shortcut-group-title">{group.title}</div>
              <div className="shortcut-list">
                {group.items.map((item) => (
                  <div className="shortcut-row" key={item.description}>
                    <span>{item.description}</span>
                    <span className="shortcut-keys">
                      {item.keys.map((key, index) => (
                        <React.Fragment key={key}>
                          {index > 0 && <span className="shortcut-plus">+</span>}
                          <kbd className="kbd">{key}</kbd>
                        </React.Fragment>
                      ))}
                    </span>
                  </div>
                ))}
              </div>
            </div>
          ))}

          <div className="alert alert-info" style={{ marginTop: '4px' }}>
            <Command size={16} />
            <span>
              Sayfa kısayolları için <kbd className="kbd">g</kbd> tuşuna basıp ardından
              ilgili harfi yazın. Form alanlarında yazarken kısayollar devre dışı kalır.
            </span>
          </div>
        </div>

        <div className="modal-footer">
          <button type="button" className="btn btn-secondary" onClick={onClose}>
            Kapat
          </button>
        </div>
      </div>
    </div>
  );
}
