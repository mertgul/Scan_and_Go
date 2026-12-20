import React, { useEffect, useMemo, useState } from 'react';
import { collection, limit, onSnapshot, orderBy, query } from 'firebase/firestore';
import {
  Activity,
  AlertCircle,
  Calendar,
  Eye,
  FileClock,
  Filter,
  Search,
  ShieldCheck,
  UserCog,
  X,
} from 'lucide-react';
import { db } from '../firebase';
import EmptyState from './common/EmptyState';

const ACTION_LABELS = {
  PRODUCT_UPDATED: 'Ürün güncellendi',
  PRODUCT_DELETED: 'Ürün silindi',
  PRODUCTS_BULK_UPDATED: 'Ürünler toplu güncellendi',
  PRODUCTS_BULK_DELETED: 'Ürünler toplu silindi',
  PRODUCTS_IMPORTED: 'Ürünler CSV içe aktarıldı',
  PRODUCTS_EXPORTED: 'Ürünler CSV dışa aktarıldı',
  COUPON_SAVED: 'Kupon kaydedildi',
  COUPON_DELETED: 'Kupon silindi',
  COUPONS_BULK_UPDATED: 'Kuponlar toplu güncellendi',
  COUPONS_BULK_DELETED: 'Kuponlar toplu silindi',
  COUPONS_IMPORTED: 'Kuponlar CSV içe aktarıldı',
  COUPONS_EXPORTED: 'Kuponlar CSV dışa aktarıldı',
  REFUND_APPROVE: 'İade onaylandı',
  REFUND_REJECT: 'İade reddedildi',
  STORE_SAVED: 'Şube kaydedildi',
  USER_ROLE_CHANGED: 'Kullanıcı rolü değiştirildi',
  ROLES_SYNCED_TO_CLAIMS: 'Roller JWT ile senkronize edildi',
  DATA_VIEW: 'Veri görüntülendi',
};

const ROLE_LABELS = {
  admin: 'Yönetici',
  manager: 'Müdür',
  staff: 'Personel',
  customer: 'Müşteri',
};

const ROLE_MATRIX = [
  {
    role: 'Yönetici (admin)',
    scope: 'Tüm modüller',
    details: 'Ürün, kupon, üye, şube, iade, grup sepeti, ortak liste, API anahtarları ve erişim kayıtları.',
  },
  {
    role: 'Müdür (manager)',
    scope: 'Operasyon + yönetim',
    details: 'Ürün, işlem, iade, grup sepeti, ortak liste, üye, kupon ve şube. Erişim kayıtları hariç.',
  },
  {
    role: 'Personel (staff)',
    scope: 'Sınırlı operasyon',
    details: 'Yalnızca ürün envanteri ve işlem geçmişi. Silme ve yönetim ekranları kapalı.',
  },
  {
    role: 'Müşteri (customer)',
    scope: 'Kendi verisi',
    details: 'Kendi profili, kendi fişleri ve kendi iade talepleri. Yönetim paneline erişemez.',
  },
];

function formatDate(value) {
  if (!value) return '-';
  const date = typeof value?.toDate === 'function' ? value.toDate() : new Date(value);
  if (Number.isNaN(date.getTime())) return '-';
  return date.toLocaleString('tr-TR', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
  });
}

function getActionBadgeClass(action = '') {
  if (action.includes('DELETE')) return 'badge-danger';
  if (action.includes('EXPORT') || action.includes('VIEW')) return 'badge-secondary';
  if (action.includes('IMPORT')) return 'badge-warning';
  if (action.includes('REFUND')) return 'badge-primary';
  return 'badge-success';
}

function getActionLabel(action) {
  return ACTION_LABELS[action] || action;
}

/**
 * Veri erişim kayıtları ekranı.
 * `audit_logs` koleksiyonunu yalnızca yönetici okuyabilir (firestore.rules).
 * Kayıtlar Cloud Functions / Admin SDK tarafından oluşturulur; istemci yazamaz.
 */
export default function AccessLogs({ userRole }) {
  const [logs, setLogs] = useState([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState('');
  const [roleFilter, setRoleFilter] = useState('all');
  const [actionFilter, setActionFilter] = useState('all');
  const [dateFrom, setDateFrom] = useState('');
  const [dateTo, setDateTo] = useState('');
  const [selectedLog, setSelectedLog] = useState(null);
  const [loadError, setLoadError] = useState('');
  const [retryKey, setRetryKey] = useState(0);

  const isAdmin = userRole === 'admin';

  useEffect(() => {
    if (!isAdmin) {
      setLoading(false);
      return undefined;
    }

    setLoadError('');
    setLoading(true);

    const logsQuery = query(
      collection(db, 'audit_logs'),
      orderBy('createdAt', 'desc'),
      limit(500)
    );

    const unsubscribe = onSnapshot(
      logsQuery,
      (snapshot) => {
        const list = [];
        snapshot.forEach((docSnap) => {
          list.push({ id: docSnap.id, ...docSnap.data() });
        });
        setLogs(list);
        setLoading(false);
      },
      (error) => {
        console.error('Error reading audit logs:', error);
        setLoadError(
          error?.code === 'permission-denied'
            ? 'Bu kayıtları okumak için yönetici yetkisi gerekiyor. Rolünüzün JWT yetkileriyle senkronize olduğundan emin olun.'
            : error?.message || 'Erişim kayıtları yüklenirken bilinmeyen bir hata oluştu.'
        );
        setLoading(false);
      }
    );

    return () => unsubscribe();
  }, [isAdmin, retryKey]);

  const actionOptions = useMemo(
    () => Array.from(new Set(logs.map((log) => log.action).filter(Boolean))).sort(),
    [logs]
  );

  const filteredLogs = useMemo(() => {
    const queryText = searchQuery.trim().toLowerCase();
    const fromTime = dateFrom ? new Date(`${dateFrom}T00:00:00`).getTime() : null;
    const toTime = dateTo ? new Date(`${dateTo}T23:59:59`).getTime() : null;

    return logs.filter((log) => {
      if (roleFilter !== 'all' && log.adminRole !== roleFilter) return false;
      if (actionFilter !== 'all' && log.action !== actionFilter) return false;

      const created = typeof log.createdAt?.toDate === 'function'
        ? log.createdAt.toDate()
        : new Date(log.createdAt || 0);
      const createdTime = created.getTime();
      if (fromTime !== null && createdTime < fromTime) return false;
      if (toTime !== null && createdTime > toTime) return false;

      if (!queryText) return true;
      const haystack = [
        log.adminEmail,
        log.adminUid,
        log.adminRole,
        log.action,
        log.targetId,
        JSON.stringify(log.details || {}),
      ]
        .filter(Boolean)
        .join(' ')
        .toLowerCase();
      return haystack.includes(queryText);
    });
  }, [logs, searchQuery, roleFilter, actionFilter, dateFrom, dateTo]);

  const todayStart = new Date();
  todayStart.setHours(0, 0, 0, 0);
  const todayCount = logs.filter((log) => {
    const created = typeof log.createdAt?.toDate === 'function'
      ? log.createdAt.toDate()
      : new Date(log.createdAt || 0);
    return created.getTime() >= todayStart.getTime();
  }).length;

  const uniqueAdmins = new Set(logs.map((log) => log.adminUid).filter(Boolean)).size;

  if (loading) {
    return (
      <div className="loading-state">
        <div className="spinner" />
      </div>
    );
  }

  if (!isAdmin) {
    return (
      <div className="card">
        <EmptyState
          icon={ShieldCheck}
          title="Bu ekran yalnızca yöneticilere açıktır"
          description="Erişim kayıtları güvenlik nedeniyle yalnızca admin rolündeki kullanıcılar tarafından görüntülenebilir."
        />
      </div>
    );
  }

  if (loadError) {
    return (
      <div className="card">
        <EmptyState
          icon={AlertCircle}
          title="Erişim kayıtları yüklenemedi"
          description={loadError}
          action={
            <button
              type="button"
              className="btn btn-secondary"
              onClick={() => setRetryKey((value) => value + 1)}
            >
              Yeniden Dene
            </button>
          }
        />
      </div>
    );
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
      <div className="metrics-grid" style={{ marginBottom: 0 }}>
        <div className="card metric-card">
          <div className="metric-top">
            <span className="metric-label">Toplam Kayıt</span>
            <div className="metric-icon" style={{ background: 'var(--primary-light)', color: 'var(--primary)' }}>
              <FileClock size={17} />
            </div>
          </div>
          <div className="metric-value">{logs.length}</div>
          <div className="metric-caption">Son 500 denetim kaydı</div>
        </div>
        <div className="card metric-card">
          <div className="metric-top">
            <span className="metric-label">Bugünkü Erişim</span>
            <div className="metric-icon" style={{ background: 'var(--success-light)', color: 'var(--success)' }}>
              <Activity size={17} />
            </div>
          </div>
          <div className="metric-value">{todayCount}</div>
          <div className="metric-caption">Bugün gerçekleşen işlem ve görüntülemeler</div>
        </div>
        <div className="card metric-card">
          <div className="metric-top">
            <span className="metric-label">İşlem Yapan Yetkili</span>
            <div className="metric-icon" style={{ background: 'var(--warning-light)', color: 'var(--warning)' }}>
              <UserCog size={17} />
            </div>
          </div>
          <div className="metric-value">{uniqueAdmins}</div>
          <div className="metric-caption">Farklı yönetici/personel hesabı</div>
        </div>
      </div>

      <div className="card">
        <div className="card-header" style={{ marginBottom: '12px' }}>
          <div>
            <div className="card-title">Rol Yetki Matrisi</div>
            <div className="card-subtitle">Hangi rolün hangi verilere erişebildiğine dair özet</div>
          </div>
          <ShieldCheck size={18} style={{ color: 'var(--primary)' }} />
        </div>
        <div className="role-matrix">
          {ROLE_MATRIX.map((row) => (
            <div className="role-matrix-row" key={row.role}>
              <span className="role-matrix-role">{row.role}</span>
              <span className="badge badge-secondary">{row.scope}</span>
              <span className="role-matrix-details">{row.details}</span>
            </div>
          ))}
        </div>
      </div>

      <div className="card filters-bar" style={{ flexWrap: 'wrap', alignItems: 'flex-end' }}>
        <div className="search-input-wrapper" style={{ minWidth: '240px' }}>
          <Search size={18} className="search-icon-inside" />
          <input
            type="text"
            className="search-input"
            placeholder="E-posta, işlem, hedef veya detay ile arayın..."
            value={searchQuery}
            onChange={(event) => setSearchQuery(event.target.value)}
          />
        </div>

        <div className="log-filter-group">
          <label className="log-filter-label">
            <Filter size={13} /> Rol
          </label>
          <select
            className="form-input"
            value={roleFilter}
            onChange={(event) => setRoleFilter(event.target.value)}
          >
            <option value="all">Tüm roller</option>
            <option value="admin">Yönetici</option>
            <option value="manager">Müdür</option>
            <option value="staff">Personel</option>
          </select>
        </div>

        <div className="log-filter-group">
          <label className="log-filter-label">Aksiyon</label>
          <select
            className="form-input"
            value={actionFilter}
            onChange={(event) => setActionFilter(event.target.value)}
          >
            <option value="all">Tüm aksiyonlar</option>
            {actionOptions.map((action) => (
              <option key={action} value={action}>{getActionLabel(action)}</option>
            ))}
          </select>
        </div>

        <div className="log-filter-group">
          <label className="log-filter-label">
            <Calendar size={13} /> Başlangıç
          </label>
          <input
            type="date"
            className="form-input"
            value={dateFrom}
            onChange={(event) => setDateFrom(event.target.value)}
          />
        </div>

        <div className="log-filter-group">
          <label className="log-filter-label">Bitiş</label>
          <input
            type="date"
            className="form-input"
            value={dateTo}
            onChange={(event) => setDateTo(event.target.value)}
          />
        </div>
      </div>

      <div className="card" style={{ padding: 0 }}>
        <div className="table-container">
          <table className="data-table">
            <thead>
              <tr>
                <th style={{ paddingLeft: '24px' }}>Tarih</th>
                <th>Yetkili</th>
                <th>Rol</th>
                <th>Aksiyon</th>
                <th>Hedef</th>
                <th>Detay</th>
                <th style={{ paddingRight: '24px', textAlign: 'right' }}>İncele</th>
              </tr>
            </thead>
            <tbody>
              {filteredLogs.map((log) => (
                <tr key={log.id}>
                  <td style={{ paddingLeft: '24px', fontSize: '12px', whiteSpace: 'nowrap' }}>
                    {formatDate(log.createdAt)}
                  </td>
                  <td>
                    <div style={{ display: 'flex', flexDirection: 'column' }}>
                      <span style={{ fontWeight: 600 }}>{log.adminEmail || 'Bilinmiyor'}</span>
                      <span style={{ fontSize: '11px', color: 'var(--text-muted)', fontFamily: 'var(--font-mono)' }}>
                        {log.adminUid ? `${String(log.adminUid).slice(0, 10)}...` : '-'}
                      </span>
                    </div>
                  </td>
                  <td>
                    <span className="badge badge-secondary">
                      {ROLE_LABELS[log.adminRole] || log.adminRole || '-'}
                    </span>
                  </td>
                  <td>
                    <span className={`badge ${getActionBadgeClass(log.action)}`}>
                      {getActionLabel(log.action)}
                    </span>
                  </td>
                  <td style={{ fontFamily: 'var(--font-mono)', fontSize: '11.5px', maxWidth: '160px', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                    {log.targetId || '-'}
                  </td>
                  <td style={{ maxWidth: '260px', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap', fontSize: '12px' }}>
                    {Object.keys(log.details || {}).length > 0
                      ? Object.entries(log.details)
                          .slice(0, 3)
                          .map(([key, value]) => `${key}: ${value}`)
                          .join(' · ')
                      : '-'}
                  </td>
                  <td style={{ paddingRight: '24px', textAlign: 'right' }}>
                    <button
                      className="btn btn-secondary btn-icon"
                      onClick={() => setSelectedLog(log)}
                      title="Kayıt detayını görüntüle"
                    >
                      <Eye size={16} />
                    </button>
                  </td>
                </tr>
              ))}
              {filteredLogs.length === 0 && (
                <tr>
                  <td colSpan="7">
                    <EmptyState
                      icon={FileClock}
                      title="Erişim kaydı bulunamadı"
                      description={
                        logs.length === 0
                          ? 'Henüz denetim kaydı oluşmamış. Cloud Functions deploy edildikten sonra yönetici işlemleri burada listelenir.'
                          : 'Mevcut filtrelerle eşleşen kayıt yok. Tarih aralığını veya rol/aksiyon filtrelerini genişletmeyi deneyin.'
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

      {selectedLog && (
        <div className="modal-overlay" onClick={() => setSelectedLog(null)}>
          <div
            className="modal-content"
            style={{ maxWidth: '520px' }}
            onClick={(event) => event.stopPropagation()}
          >
            <div className="modal-header">
              <div>
                <h3 className="modal-title">Denetim Kaydı Detayı</h3>
                <p className="card-subtitle">{getActionLabel(selectedLog.action)}</p>
              </div>
              <button
                type="button"
                className="modal-close-btn"
                onClick={() => setSelectedLog(null)}
                data-modal-close
                aria-label="Kapat"
              >
                <X size={20} />
              </button>
            </div>
            <div className="modal-body">
              <div className="log-detail-grid">
                <div><span>Tarih</span><strong>{formatDate(selectedLog.createdAt)}</strong></div>
                <div><span>Yetkili</span><strong>{selectedLog.adminEmail || '-'}</strong></div>
                <div><span>Rol</span><strong>{ROLE_LABELS[selectedLog.adminRole] || selectedLog.adminRole || '-'}</strong></div>
                <div><span>Aksiyon</span><strong>{selectedLog.action || '-'}</strong></div>
                <div><span>Hedef</span><strong>{selectedLog.targetId || '-'}</strong></div>
                <div><span>UID</span><strong style={{ fontFamily: 'var(--font-mono)', fontSize: '11px' }}>{selectedLog.adminUid || '-'}</strong></div>
              </div>
              <div>
                <div className="form-label" style={{ marginBottom: '6px' }}>Detaylar</div>
                <pre className="log-detail-json">
                  {JSON.stringify(selectedLog.details || {}, null, 2)}
                </pre>
              </div>
            </div>
            <div className="modal-footer">
              <button type="button" className="btn btn-secondary" onClick={() => setSelectedLog(null)}>
                Kapat
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
