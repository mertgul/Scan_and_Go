import React from 'react';
import { Inbox } from 'lucide-react';

/**
 * Tablolarda ve listelerde kullanılan tutarlı boş durum bileşeni.
 * İkon, başlık, açıklama ve isteğe bağlı aksiyon içerir.
 */
export default function EmptyState({
  icon: Icon = Inbox,
  title = 'Kayıt bulunamadı',
  description = 'Bu görünüm için henüz veri yok veya filtrelerinizi daraltmış olabilirsiniz.',
  action = null,
  compact = false,
}) {
  return (
    <div className={`empty-state ${compact ? 'compact' : ''}`}>
      <div className="empty-state-icon">
        <Icon size={compact ? 20 : 24} />
      </div>
      <div className="empty-state-text">
        <div className="empty-state-title">{title}</div>
        {description && <p className="empty-state-description">{description}</p>}
      </div>
      {action && <div className="empty-state-action">{action}</div>}
    </div>
  );
}
