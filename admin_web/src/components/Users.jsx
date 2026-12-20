import React, { useState, useEffect } from 'react';
import { collection, onSnapshot, doc, runTransaction, query, orderBy, limit } from 'firebase/firestore';
import { httpsCallable } from 'firebase/functions';
import { db, functions } from '../firebase';
import { logAdminAction } from '../services/adminService';
import UserTable from './users/UserTable';
import UserModal from './users/UserModal';

export default function Users({ userRole }) {
  const [users, setUsers] = useState([]);
  const [receipts, setReceipts] = useState([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState('');
  
  // Modal state
  const [selectedUser, setSelectedUser] = useState(null);

  const isStaff = userRole !== 'admin';

  useEffect(() => {
    // 1. Listen to users list
    const qUsers = query(collection(db, 'users'), limit(300));
    const unsubUsers = onSnapshot(qUsers, (snapshot) => {
      const list = [];
      snapshot.forEach((doc) => {
        list.push({ id: doc.id, ...doc.data() });
      });
      setUsers(list);
      setLoading(false);
    }, (err) => {
      console.error("Error loading users:", err);
      setLoading(false);
    });

    // 2. Listen to receipts globally (to pass to modal history tab)
    const qReceipts = query(collection(db, 'receipts'), orderBy('date', 'desc'), limit(250));
    const unsubReceipts = onSnapshot(qReceipts, (snapshot) => {
      const list = [];
      snapshot.forEach((doc) => {
        list.push(doc.data());
      });
      setReceipts(list);
    }, (err) => {
      console.error("Error loading user receipts:", err);
    });

    return () => {
      unsubUsers();
      unsubReceipts();
    };
  }, []);

  const handleOpenInspect = (u) => {
    setSelectedUser(u);
  };

  const handleUpdateUser = async (newRole, adjustType, adjustAmount, adjustPointsType, adjustPointsAmount) => {
    if (userRole !== 'admin') return false;
    
    try {
      const userRef = doc(db, 'users', selectedUser.uid);

      // Rol değişikliği varsa YALNIZCA Cloud Function (`setUserRole`) üzerinden Firebase Custom Claims'i mühürle;
      // Cloud Function başarısız olursa doğrudan Firestore üzerinden güvensiz rol yazımı yapılmaz.
      if (newRole !== selectedUser.role) {
        const setUserRoleFn = httpsCallable(functions, 'setUserRole');
        await setUserRoleFn({ targetUid: selectedUser.uid, newRole });
      }

      let nextBalance = Number(selectedUser.balance || 0);
      let nextPoints = Number(selectedUser.loyaltyPoints || 0);

      if (adjustAmount !== null || adjustPointsAmount !== null) {
        await runTransaction(db, async (transaction) => {
          const userSnap = await transaction.get(userRef);
          if (!userSnap.exists()) {
            throw new Error('Kullanıcı dokümanı bulunamadı.');
          }
          const latest = userSnap.data() || {};
          const updates = {};

          if (adjustAmount !== null) {
            const latestBalance = Number(latest.balance || 0);
            const balanceChange = adjustType === 'subtract' ? -adjustAmount : adjustAmount;
            if (latestBalance + balanceChange < 0) {
              throw new Error('Kullanıcı bakiyesi eksiye düşemez.');
            }
            nextBalance = latestBalance + balanceChange;
            updates.balance = nextBalance;
          } else {
            nextBalance = Number(latest.balance || 0);
          }

          if (adjustPointsAmount !== null) {
            const latestPoints = Number(latest.loyaltyPoints || 0);
            const pointsChange = adjustPointsType === 'subtract' ? -adjustPointsAmount : adjustPointsAmount;
            if (latestPoints + pointsChange < 0) {
              throw new Error('Kullanıcı sadakat puanı eksiye düşemez.');
            }
            nextPoints = latestPoints + pointsChange;
            updates.loyaltyPoints = nextPoints;
          } else {
            nextPoints = Number(latest.loyaltyPoints || 0);
          }

          transaction.update(userRef, updates);
        });

        await logAdminAction({
          action: 'USER_BALANCE_POINTS_UPDATED',
          targetId: selectedUser.uid,
          details: {
            adjustType: adjustAmount !== null ? adjustType : null,
            adjustAmount,
            adjustPointsType: adjustPointsAmount !== null ? adjustPointsType : null,
            adjustPointsAmount,
            nextBalance,
            nextPoints,
          },
        });
      }

      // Update selectedUser state locally to reflect live in modal
      setSelectedUser({
        ...selectedUser,
        role: newRole,
        balance: nextBalance,
        loyaltyPoints: nextPoints,
      });

      return true;
    } catch (err) {
      console.error("Error updating user Firestore details:", err);
      return false;
    }
  };

  const getRoleBadgeClass = (r) => {
    if (r === 'admin') return 'badge-primary';
    if (r === 'manager') return 'badge-warning';
    if (r === 'staff') return 'badge-success';
    return 'badge-secondary';
  };

  const getRoleText = (r) => {
    if (r === 'admin') return 'Yönetici';
    if (r === 'manager') return 'Müdür';
    if (r === 'staff') return 'Personel';
    return 'Müşteri';
  };

  // Filter users by search query
  const filteredUsers = users.filter((u) => {
    const q = searchQuery.toLowerCase();
    const name = (u.displayName || u.username || '').toLowerCase();
    const email = (u.email || '').toLowerCase();
    const uid = (u.uid || '').toLowerCase();
    return name.includes(q) || email.includes(q) || uid.includes(q);
  });

  // Filter receipts for the selected user
  const userReceipts = selectedUser 
    ? receipts.filter((r) => r.userId === selectedUser.uid)
    : [];

  if (loading) {
    return (
      <div style={{ display: 'flex', flexGrow: 1, alignItems: 'center', justifyContent: 'center' }}>
        <div style={{ width: '40px', height: '40px', border: '4px solid var(--border-color)', borderTopColor: 'var(--primary)', borderRadius: '50%', animation: 'spin 1s linear infinite' }}></div>
      </div>
    );
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
      
      <UserTable 
        filteredUsers={filteredUsers}
        searchQuery={searchQuery}
        setSearchQuery={setSearchQuery}
        handleOpenInspect={handleOpenInspect}
        getRoleBadgeClass={getRoleBadgeClass}
        getRoleText={getRoleText}
      />

      {selectedUser && (
        <UserModal 
          selectedUser={selectedUser}
          onClose={() => setSelectedUser(null)}
          onUpdateUser={handleUpdateUser}
          userReceipts={userReceipts}
          isStaff={isStaff}
        />
      )}

    </div>
  );
}
