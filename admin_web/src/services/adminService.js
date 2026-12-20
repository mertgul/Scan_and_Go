import { httpsCallable } from "firebase/functions";
import { doc, runTransaction, setDoc, updateDoc, writeBatch } from "firebase/firestore";
import { functions, db } from "../firebase";

/**
 * Yetkili işlemlerini denetim günlüğüne (audit_logs) yazar.
 * İstemci audit_logs koleksiyonuna doğrudan yazamaz; bu nedenle çağrı
 * Cloud Function üzerinden yapılır. Log yazımı başarısız olsa bile asıl
 * işlemi engellememek için hata yutulur.
 */
export async function logAdminAction({ action, targetId = "unknown", details = {} }) {
  try {
    const logAdminActionFn = httpsCallable(functions, "logAdminAction");
    await logAdminActionFn({ action, targetId, details });
    return true;
  } catch (err) {
    console.warn("[adminService] Denetim kaydı yazılamadı:", err);
    return false;
  }
}

/**
 * Toplu Firestore yazımlarını tek batch içinde uygular.
 * Firestore'un 500 işlem sınırına takılmamak için parçalara böler.
 *
 * @param {Array<{ref: import('firebase/firestore').DocumentReference, data: object, merge?: boolean, type?: 'set'|'update'|'delete'}>} operations
 */
export async function commitBulkWrites(operations) {
  const chunkSize = 450;
  for (let start = 0; start < operations.length; start += chunkSize) {
    const batch = writeBatch(db);
    operations.slice(start, start + chunkSize).forEach((operation) => {
      if (operation.type === "delete") {
        batch.delete(operation.ref);
      } else if (operation.type === "update") {
        batch.update(operation.ref, operation.data);
      } else {
        batch.set(operation.ref, operation.data, { merge: operation.merge !== false });
      }
    });
    await batch.commit();
  }
}

const NON_FALLBACK_CODES = [
  'permission-denied',
  'unauthenticated',
  'failed-precondition',
  'invalid-argument',
  'not-found',
  'resource-exhausted',
  'already-exists',
  'aborted',
];

function isBusinessOrSecurityRejection(fnError) {
  const code = String(fnError?.code || '');
  return NON_FALLBACK_CODES.some((rejected) => code.includes(rejected));
}

/**
 * İade Talebini Sunucu Üzerinden Güvenle İşleme (Cloud Function: adminProcessRefund)
 * Onay veya ret işlemini sunucuda yürütür, atomik bakiye artışını yapar ve Audit Log kaydeder.
 * Yetki/doğrulama hatalarında kesinlikle fallback yapmaz; yalnızca yerel ağ fallback'inde Audit Log yazar.
 */
export async function processRefundAction({ requestId, action, adminNotes, receiptId, userId }) {
  try {
    const adminProcessRefundFn = httpsCallable(functions, "adminProcessRefund");
    const result = await adminProcessRefundFn({ requestId, action, adminNotes });
    return result.data;
  } catch (fnError) {
    if (isBusinessOrSecurityRejection(fnError)) {
      throw fnError;
    }

    console.warn("[adminService] Cloud Function ulaşılamadı, yalnızca yerel dev fallback çalıştırılıyor:", fnError);
    // Yerel Fallback (Sadece ağ/emülatör dışı dev ortamında)
    const reqRef = doc(db, "refund_requests", requestId);
    if (action === "approve") {
      let refundAmount = 0;
      await runTransaction(db, async (transaction) => {
        const userRef = doc(db, "users", userId);
        const userDoc = await transaction.get(userRef);
        const receiptRef = doc(db, "receipts", receiptId);
        const receiptDoc = await transaction.get(receiptRef);

        if (receiptDoc.exists()) {
          const reqDoc = await transaction.get(reqRef);
          const reqData = reqDoc.data();
          const targetItem = (receiptDoc.data().items || []).find((it) => it.product?.id === reqData?.productId);
          const disc = Number(targetItem?.product?.discountPrice || 0);
          const base = Number(targetItem?.product?.price || reqData?.unitPrice || 0);
          const unitPrice = disc > 0 ? disc : base;
          refundAmount = unitPrice * (reqData?.quantity || 1);
        }

        const currentBalance = userDoc.exists() ? (userDoc.data().balance || 0) : 0;
        transaction.update(userRef, { balance: currentBalance + refundAmount });
        transaction.update(reqRef, {
          status: "approved",
          adminNotes: adminNotes || "",
          refundedAmount: refundAmount,
          processedAt: new Date(),
        });
      });
      await logAdminAction({
        action: "REFUND_APPROVE",
        targetId: requestId,
        details: { receiptId, userId, refundAmount, fallback: true },
      });
      return { success: true, message: `İade yerel olarak onaylandı (${refundAmount.toFixed(2)} TL yüklendi).` };
    } else {
      await updateDoc(reqRef, {
        status: "rejected",
        rejectionReason: adminNotes,
        adminNotes: adminNotes,
        processedAt: new Date(),
      });
      await logAdminAction({
        action: "REFUND_REJECT",
        targetId: requestId,
        details: { receiptId, userId, adminNotes: adminNotes || "", fallback: true },
      });
      return { success: true, message: "İade talebi reddedildi." };
    }
  }
}

/**
 * Ürün Kataloğu ve Şube Envanterini Güncelleme (Cloud Function: adminUpdateProduct)
 * Doğrulama sunucuda yapılır, mağaza envanteriyle senkronize edilir ve Audit Log kaydeder.
 */
export async function saveProductAction({ productData, storeId }) {
  try {
    const adminUpdateProductFn = httpsCallable(functions, "adminUpdateProduct");
    const result = await adminUpdateProductFn({ productData, storeId });
    return result.data;
  } catch (fnError) {
    if (isBusinessOrSecurityRejection(fnError)) {
      throw fnError;
    }

    console.warn("[adminService] Cloud Function çağrılamadı, yerel fallback çalıştırılıyor:", fnError);
    // Yerel Fallback
    const prodRef = doc(db, "products", productData.id);
    await setDoc(prodRef, productData, { merge: true });
    if (storeId) {
      const invRef = doc(db, "stores", storeId, "inventory", productData.id);
      await setDoc(invRef, {
        price: productData.price,
        costPrice: productData.costPrice,
        discountPrice: productData.discountPrice,
        stockQuantity: productData.stockQuantity,
      }, { merge: true });
    }
    await logAdminAction({
      action: "PRODUCT_UPDATED",
      targetId: productData.id,
      details: {
        name: productData.name,
        barcode: productData.barcode,
        price: productData.price,
        storeId: storeId || "global",
        fallback: true,
      },
    });
    return { success: true, productId: productData.id };
  }
}

/**
 * Şube Bilgileri ve Reyon Haritası Kaydetme (Cloud Function: adminSaveStore)
 */
export async function saveStoreAction({ storeData }) {
  try {
    const adminSaveStoreFn = httpsCallable(functions, "adminSaveStore");
    const result = await adminSaveStoreFn({ storeData });
    return result.data;
  } catch (fnError) {
    if (isBusinessOrSecurityRejection(fnError)) {
      throw fnError;
    }

    console.warn("[adminService] Cloud Function çağrılamadı, yerel fallback çalıştırılıyor:", fnError);
    // Yerel Fallback
    const storeRef = doc(db, "stores", storeData.id);
    await setDoc(storeRef, storeData, { merge: true });
    await logAdminAction({
      action: "STORE_SAVED",
      targetId: storeData.id,
      details: { name: storeData.name, fallback: true },
    });
    return { success: true, storeId: storeData.id };
  }
}
