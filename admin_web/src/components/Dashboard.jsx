import React, { useState, useEffect, useMemo, useCallback } from 'react';
import { collection, onSnapshot, query, orderBy, limit } from 'firebase/firestore';
import { db } from '../firebase';
import DashboardStats from './dashboard/DashboardStats';
import DashboardCharts from './dashboard/DashboardCharts';
import EmptyState from './common/EmptyState';
import { Receipt } from 'lucide-react';

export default function Dashboard({ selectedStoreId, onViewAllTransactions }) {
  const [receipts, setReceipts] = useState([]);
  const [loading, setLoading] = useState(true);
  const [stats, setStats] = useState({
    totalSales: 0,
    totalProfit: 0,
    totalTx: 0,
    avgTicket: 0,
    itemsSold: 0,
    totalAudits: 0,
    approvedAudits: 0,
    rejectedAudits: 0
  });

  const [weeklyData, setWeeklyData] = useState([]);
  const [categoryData, setCategoryData] = useState([]);

  useEffect(() => {
    const q = query(collection(db, 'receipts'), orderBy('date', 'desc'), limit(250));
    const unsubscribe = onSnapshot(q, (snapshot) => {
      const fetchedReceipts = [];
      snapshot.forEach((doc) => {
        fetchedReceipts.push(doc.data());
      });
      setReceipts(fetchedReceipts);
      setLoading(false);
    }, (error) => {
      console.error("Error reading live transactions:", error);
      setLoading(false);
    });

    return () => unsubscribe();
  }, []);

  const filteredReceipts = useMemo(
    () => receipts.filter(r => !selectedStoreId || r.storeId === selectedStoreId),
    [receipts, selectedStoreId]
  );

  const calculateDashboardStats = useCallback((data) => {
    let sales = 0;
    let profit = 0;
    let itemsCount = 0;
    let audits = 0;
    let approved = 0;
    let rejected = 0;
    const txCount = data.length;

    const categoriesMap = {};
    const daysMap = {};
    const today = new Date();
    for (let i = 6; i >= 0; i--) {
      const d = new Date();
      d.setDate(today.getDate() - i);
      const dateStr = d.toLocaleDateString('tr-TR', { weekday: 'short' });
      const fullDate = d.toISOString().split('T')[0];
      daysMap[fullDate] = { dayName: dateStr, sales: 0, profit: 0 };
    }

    data.forEach((r) => {
      sales += r.totalAmount || 0;
      if (r.auditStatus && r.auditStatus !== 'none') {
        audits++;
        if (r.auditStatus === 'approved') approved++;
        if (r.auditStatus === 'rejected') rejected++;
      }
      let cost = 0;
      if (r.items && Array.isArray(r.items)) {
        r.items.forEach((item) => {
          itemsCount += item.quantity || 0;
          const prodCost = item.product?.costPrice || (item.product?.price || 0) * 0.6;
          cost += prodCost * (item.quantity || 0);

          const cat = item.product?.turkishCategory || item.product?.category || 'Diğer';
          categoriesMap[cat] = (categoriesMap[cat] || 0) + (item.product?.price || 0) * (item.quantity || 0);
        });
      }

      const receiptProfit = (r.subtotal - r.savings) - cost;
      profit += receiptProfit;

      if (typeof r.date === 'string' && r.date.includes('T')) {
        const rDate = r.date.split('T')[0];
        if (daysMap[rDate]) {
          daysMap[rDate].sales += Number(r.totalAmount || 0);
          daysMap[rDate].profit += receiptProfit;
        }
      }
    });

    setStats({
      totalSales: sales,
      totalProfit: profit,
      totalTx: txCount,
      avgTicket: txCount > 0 ? sales / txCount : 0,
      itemsSold: itemsCount,
      totalAudits: audits,
      approvedAudits: approved,
      rejectedAudits: rejected
    });

    const formattedWeekly = Object.keys(daysMap).map((key) => ({
      name: daysMap[key].dayName,
      sales: parseFloat(daysMap[key].sales.toFixed(2)),
      profit: parseFloat(daysMap[key].profit.toFixed(2))
    }));
    setWeeklyData(formattedWeekly);

    const formattedCategory = Object.keys(categoriesMap).map((key) => ({
      name: key,
      value: parseFloat(categoriesMap[key].toFixed(2))
    })).sort((a, b) => b.value - a.value);
    setCategoryData(formattedCategory);
  }, []);

  useEffect(() => {
    calculateDashboardStats(filteredReceipts);
  }, [filteredReceipts, calculateDashboardStats]);

  if (loading) {
    return (
      <div style={{ display: 'flex', flexGrow: 1, alignItems: 'center', justifyContent: 'center' }}>
        <div style={{ width: '40px', height: '40px', border: '4px solid var(--border-color)', borderTopColor: 'var(--primary)', borderRadius: '50%', animation: 'spin 1s linear infinite' }}></div>
      </div>
    );
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      
      <DashboardStats stats={stats} />

      <DashboardCharts weeklyData={weeklyData} categoryData={categoryData} />

      {stats.totalAudits > 0 && (
        <div className="card">
          <div className="card-header">
            <div>
              <h3 className="card-title">Sepet Güvenlik Denetimi</h3>
              <p className="card-subtitle">Otomatik denetimlerin sonuç dağılımı</p>
            </div>
          </div>
          <div className="audit-grid">
            <div className="audit-tile">
              <div className="audit-label">Toplam Denetim</div>
              <div className="audit-value">{stats.totalAudits} Fiş</div>
            </div>
            <div className="audit-tile success">
              <div className="audit-label">Doğrulanan</div>
              <div className="audit-value">{stats.approvedAudits} Fiş</div>
            </div>
            <div className="audit-tile danger">
              <div className="audit-label">Uyuşmazlık</div>
              <div className="audit-value">{stats.rejectedAudits} Fiş</div>
            </div>
          </div>
        </div>
      )}

      <div className="card">
        <div className="card-header">
          <div>
            <h3 className="card-title">Son İşlemler</h3>
            <p className="card-subtitle">Canlı olarak güncellenen son satışlar</p>
          </div>
          <button className="btn btn-secondary" onClick={onViewAllTransactions}>
            Tümünü Gör
          </button>
        </div>
        <div className="table-container">
          <table className="data-table">
            <thead>
              <tr>
                <th>Fiş No</th>
                <th>Tarih</th>
                <th>Ödeme Tipi</th>
                <th>Miktar</th>
                <th>İndirim</th>
                <th>Durum</th>
              </tr>
            </thead>
            <tbody>
              {filteredReceipts.slice(0, 5).map((r) => {
                const dateObj = r.date ? new Date(r.date) : null;
                const dateStr =
                  dateObj && !Number.isNaN(dateObj.getTime())
                    ? dateObj.toLocaleString('tr-TR', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' })
                    : '-';
                const totalAmount = Number(r.totalAmount || 0);
                const savings = Number(r.savings || 0);
                return (
                  <tr key={r.id}>
                    <td style={{ fontFamily: 'var(--font-mono)', fontWeight: 'bold' }}>{r.id}</td>
                    <td>{dateStr}</td>
                    <td>
                      <span className="badge badge-success" style={{ backgroundColor: 'var(--primary-light)', color: 'var(--primary)' }}>
                        {r.paymentMethod === 'Credit Card' ? 'Kredi Kartı' : (r.paymentMethod === 'Wallet' || r.paymentMethod === 'Cüzdan' ? 'Cüzdan' : r.paymentMethod)}
                      </span>
                    </td>
                    <td style={{ fontWeight: 'bold' }}>{totalAmount.toFixed(2)} TL</td>
                    <td style={{ color: 'var(--danger)' }}>{savings > 0 ? `-${savings.toFixed(2)} TL` : '-'}</td>
                    <td>
                      {r.auditStatus && r.auditStatus !== 'none' ? (
                        <span className={`badge ${
                          r.auditStatus === 'approved' ? 'badge-success' : (r.auditStatus === 'rejected' ? 'badge-danger' : 'badge-warning')
                        }`}>
                          {r.auditStatus === 'approved' ? 'Denetim: Geçti' : (r.auditStatus === 'rejected' ? 'Denetim: Kaldı' : 'Denetim Bekliyor')}
                        </span>
                      ) : (
                        <span className="badge badge-success" style={{ opacity: 0.7 }}>Normal Geçiş</span>
                      )}
                    </td>
                  </tr>
                );
              })}
              {filteredReceipts.length === 0 && (
                <tr>
                  <td colSpan="6">
                    <EmptyState
                      icon={Receipt}
                      title="Henüz işlem gerçekleşmedi"
                      description="Seçili şubede tamamlanmış bir satış bulunmuyor. Yeni işlemler otomatik olarak burada listelenir."
                      compact
                    />
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </div>

    </div>
  );
}
