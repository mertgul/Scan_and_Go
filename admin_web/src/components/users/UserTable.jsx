import React from 'react';
import { Search, User, ChevronRight, Users } from 'lucide-react';
import EmptyState from '../common/EmptyState';

export default function UserTable({
  filteredUsers,
  searchQuery,
  setSearchQuery,
  handleOpenInspect,
  getRoleBadgeClass,
  getRoleText
}) {
  return (
    <>
      {/* Search Header Bar */}
      <div className="card filters-bar">
        <div className="search-input-wrapper" style={{ maxWidth: '450px' }}>
          <Search size={18} className="search-icon-inside" />
          <input
            type="text"
            className="search-input"
            placeholder="İsim, e-posta adresi veya üye ID ile arayın..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
          />
        </div>
      </div>

      {/* Members Grid/Table */}
      <div className="card" style={{ padding: '0px' }}>
        <div className="table-container">
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ paddingLeft: '24px' }}>Üye Profili</th>
                <th>E-posta Adresi</th>
                <th>Rol Yetkisi</th>
                <th>Cüzdan Bakiyesi</th>
                <th>Sadakat Puanı</th>
                <th>Kayıt Durumu</th>
                <th style={{ paddingRight: '24px', textAlign: 'right' }}>Denetle</th>
              </tr>
            </thead>
            <tbody>
              {filteredUsers.map((u) => (
                <tr key={u.uid}>
                  <td style={{ paddingLeft: '24px' }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
                      <div className="user-avatar" style={{ margin: 0, width: '38px', height: '38px', borderRadius: '10px' }}>
                        <User size={18} />
                      </div>
                      <div style={{ display: 'flex', flexDirection: 'column' }}>
                        <span style={{ fontWeight: '700' }}>{u.displayName || u.username || 'İsimsiz Kullanıcı'}</span>
                        <span style={{ fontSize: '11px', color: 'var(--text-muted)', fontFamily: 'var(--font-mono)' }}>ID: {u.uid.substring(0, 8)}...</span>
                      </div>
                    </div>
                  </td>
                  <td>{u.email}</td>
                  <td>
                    <span 
                      className={`badge ${getRoleBadgeClass(u.role)}`}
                      style={u.role !== 'admin' && u.role !== 'manager' && u.role !== 'staff' ? { backgroundColor: 'var(--primary-light)', color: 'var(--primary)' } : {}}
                    >
                      {getRoleText(u.role)}
                    </span>
                  </td>
                  <td>
                    <span style={{ fontWeight: '800', color: 'var(--primary)' }}>
                      {(u.balance || 0).toFixed(2)} TL
                    </span>
                  </td>
                  <td>
                    <span style={{ fontWeight: 'bold', color: 'var(--warning)' }}>
                      {u.loyaltyPoints || 0} Puan
                    </span>
                  </td>
                  <td>
                    <span className="badge badge-success">Aktif Üye</span>
                  </td>
                  <td style={{ paddingRight: '24px', textAlign: 'right' }}>
                    <button className="btn btn-secondary btn-icon" onClick={() => handleOpenInspect(u)} title="Detaylı Denetle">
                      <ChevronRight size={16} />
                    </button>
                  </td>
                </tr>
              ))}
              {filteredUsers.length === 0 && (
                <tr>
                  <td colSpan="7">
                    <EmptyState
                      icon={Users}
                      title={searchQuery ? 'Aramanızla eşleşen üye yok' : 'Henüz kayıtlı üye yok'}
                      description={
                        searchQuery
                          ? `"${searchQuery}" için isim, e-posta veya üye ID eşleşmesi bulunamadı.`
                          : 'Uygulamaya kaydolan üyeler burada listelenir.'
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
    </>
  );
}
