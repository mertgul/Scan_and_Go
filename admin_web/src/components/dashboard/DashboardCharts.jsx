import React from 'react';
import {
  ResponsiveContainer,
  LineChart,
  Line,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  PieChart,
  Pie,
  Cell,
  Legend
} from 'recharts';

const COLORS = [
  '#0f766e',
  '#0284c7',
  '#6366f1',
  '#d97706',
  '#dc2626',
  '#0891b2',
  '#7c3aed'
];

const TOOLTIP_STYLE = {
  backgroundColor: 'var(--bg-card)',
  border: '1px solid var(--border-color)',
  borderRadius: '8px',
  boxShadow: '0 8px 24px rgba(15, 23, 42, 0.12)',
  fontSize: '12px',
  padding: '8px 10px'
};

const AXIS_TICK = { fontSize: 11, fill: 'var(--text-muted)' };

export default function DashboardCharts({ weeklyData, categoryData }) {
  const totalCategoryValue = categoryData.reduce(
    (sum, entry) => sum + Number(entry.value || 0),
    0
  );

  return (
    <div className="charts-grid">
      {/* Weekly Revenue Chart */}
      <div className="card">
        <div className="card-header">
          <div>
            <h3 className="card-title">Haftalık Performans</h3>
            <p className="card-subtitle">Son 7 günün cirosu ve net kârı</p>
          </div>
        </div>

        <div style={{ width: '100%', height: '300px' }}>
          {weeklyData.length > 0 ? (
            <ResponsiveContainer>
              <LineChart data={weeklyData} margin={{ top: 8, right: 8, left: -18, bottom: 0 }}>
                <CartesianGrid
                  strokeDasharray="3 3"
                  stroke="var(--border-color)"
                  vertical={false}
                />
                <XAxis
                  dataKey="name"
                  tick={AXIS_TICK}
                  tickLine={false}
                  axisLine={{ stroke: 'var(--border-color)' }}
                />
                <YAxis
                  tick={AXIS_TICK}
                  tickLine={false}
                  axisLine={false}
                  width={52}
                />
                <Tooltip
                  contentStyle={TOOLTIP_STYLE}
                  labelStyle={{ color: 'var(--text-primary)', fontWeight: 600, marginBottom: 4 }}
                  formatter={(value) => `${Number(value || 0).toFixed(2)} TL`}
                  cursor={{ stroke: 'var(--border-strong)' }}
                />
                <Legend
                  verticalAlign="top"
                  align="right"
                  height={28}
                  iconType="circle"
                  iconSize={8}
                  wrapperStyle={{ fontSize: 12 }}
                />
                <Line
                  type="monotone"
                  dataKey="sales"
                  name="Ciro"
                  stroke="#0f766e"
                  strokeWidth={2}
                  dot={false}
                  activeDot={{ r: 4 }}
                />
                <Line
                  type="monotone"
                  dataKey="profit"
                  name="Net Kâr"
                  stroke="#0284c7"
                  strokeWidth={2}
                  dot={false}
                  activeDot={{ r: 4 }}
                />
              </LineChart>
            </ResponsiveContainer>
          ) : (
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                height: '100%',
                color: 'var(--text-muted)',
                fontSize: '13px'
              }}
            >
              Bu dönem için satış verisi bulunmuyor.
            </div>
          )}
        </div>
      </div>

      {/* Category Share Chart */}
      <div className="card" style={{ display: 'flex', flexDirection: 'column' }}>
        <div className="card-header">
          <div>
            <h3 className="card-title">Kategori Dağılımı</h3>
            <p className="card-subtitle">Ciroya göre kategori payı</p>
          </div>
        </div>

        <div
          style={{
            width: '100%',
            height: '210px',
            display: 'flex',
            justifyContent: 'center',
            alignItems: 'center'
          }}
        >
          {categoryData.length > 0 ? (
            <ResponsiveContainer>
              <PieChart>
                <Pie
                  data={categoryData}
                  cx="50%"
                  cy="50%"
                  innerRadius={58}
                  outerRadius={82}
                  paddingAngle={2}
                  dataKey="value"
                  stroke="var(--bg-card)"
                  strokeWidth={2}
                >
                  {categoryData.map((entry, index) => (
                    <Cell key={`cell-${index}`} fill={COLORS[index % COLORS.length]} />
                  ))}
                </Pie>
                <Tooltip
                  contentStyle={TOOLTIP_STYLE}
                  formatter={(value) => `${Number(value || 0).toFixed(2)} TL`}
                />
              </PieChart>
            </ResponsiveContainer>
          ) : (
            <div style={{ color: 'var(--text-muted)', fontSize: '13px' }}>
              Satış kaydı bulunamadı
            </div>
          )}
        </div>

        <div
          style={{
            display: 'flex',
            flexDirection: 'column',
            gap: '8px',
            marginTop: '4px'
          }}
        >
          {categoryData.slice(0, 5).map((entry, idx) => {
            const share = totalCategoryValue > 0
              ? (Number(entry.value || 0) / totalCategoryValue) * 100
              : 0;
            return (
              <div
                key={entry.name}
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  gap: '12px',
                  fontSize: '12px'
                }}
              >
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px', minWidth: 0 }}>
                  <span
                    style={{
                      width: '8px',
                      height: '8px',
                      borderRadius: '2px',
                      flexShrink: 0,
                      backgroundColor: COLORS[idx % COLORS.length]
                    }}
                  />
                  <span
                    style={{
                      fontWeight: 500,
                      color: 'var(--text-secondary)',
                      overflow: 'hidden',
                      textOverflow: 'ellipsis',
                      whiteSpace: 'nowrap'
                    }}
                  >
                    {entry.name}
                  </span>
                </div>
                <span style={{ color: 'var(--text-muted)', fontVariantNumeric: 'tabular-nums' }}>
                  %{share.toFixed(1)}
                </span>
              </div>
            );
          })}
          {categoryData.length === 0 && (
            <span style={{ fontSize: '12px', color: 'var(--text-muted)' }}>
              Kategori verisi bulunmuyor.
            </span>
          )}
        </div>
      </div>
    </div>
  );
}
