import React from 'react';
import { DollarSign, Percent, ShoppingBag, TrendingUp } from 'lucide-react';

/**
 * Dashboard üst bölümündeki temel göstergeler.
 * Değerler tabular rakamlarla hizalanır; her kart tek bir metriğe odaklanır.
 */
export default function DashboardStats({ stats }) {
  const formatTL = (value) =>
    `${Number(value || 0).toLocaleString('tr-TR', {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2
    })} TL`;

  const cards = [
    {
      label: 'Toplam Satış',
      value: formatTL(stats.totalSales),
      caption: 'Tüm şubeler',
      icon: DollarSign,
      background: 'var(--primary-light)',
      color: 'var(--primary)'
    },
    {
      label: 'Net Kâr',
      value: formatTL(stats.totalProfit),
      caption: 'Maliyet sonrası',
      icon: TrendingUp,
      background: 'var(--success-light)',
      color: 'var(--success)'
    },
    {
      label: 'İşlem Sayısı',
      value: Number(stats.totalTx || 0).toLocaleString('tr-TR'),
      caption: 'Tamamlanan satış',
      icon: ShoppingBag,
      background: 'var(--secondary-glow)',
      color: 'var(--secondary)'
    },
    {
      label: 'Ortalama Sepet',
      value: formatTL(stats.avgTicket),
      caption: 'İşlem başına ortalama',
      icon: Percent,
      background: 'var(--warning-light)',
      color: 'var(--warning)'
    }
  ];

  return (
    <div className="metrics-grid">
      {cards.map((card) => {
        const Icon = card.icon;
        return (
          <div className="card metric-card" key={card.label}>
            <div className="metric-top">
              <span className="metric-label">{card.label}</span>
              <div
                className="metric-icon"
                style={{ backgroundColor: card.background, color: card.color }}
              >
                <Icon size={17} />
              </div>
            </div>
            <div className="metric-value">{card.value}</div>
            <span className="metric-caption">{card.caption}</span>
          </div>
        );
      })}
    </div>
  );
}
