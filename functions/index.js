const functions = require('firebase-functions');
const admin = require('firebase-admin');
const crypto = require('crypto');

admin.initializeApp();
const db = admin.firestore();

function isMockAuthAllowed() {
  return process.env.FUNCTIONS_EMULATOR === 'true' && process.env.ALLOW_MOCK_AUTH === 'true';
}

function isSandboxSimulationAllowed() {
  return process.env.FUNCTIONS_EMULATOR === 'true' || process.env.ALLOW_SANDBOX_SIMULATION === 'true';
}

function assertSafeDocId(rawId, fieldName = 'productId') {
  if (rawId === undefined || rawId === null || rawId === '') return null;
  if (typeof rawId !== 'string') {
    throw new functions.https.HttpsError('invalid-argument', `Geçersiz ${fieldName} tipi.`);
  }
  const trimmed = rawId.trim();
  if (!trimmed) return null;
  if (
    trimmed === '.' ||
    trimmed === '..' ||
    trimmed.includes('/') ||
    trimmed.includes('\\') ||
    !/^[a-zA-Z0-9._:-]{1,128}$/.test(trimmed)
  ) {
    throw new functions.https.HttpsError('invalid-argument', `Geçersiz ${fieldName} karakteri veya biçimi.`);
  }
  return trimmed;
}

function resolveAuthenticatedUid(context, data) {
  if (context.auth && context.auth.uid) {
    const authUid = String(context.auth.uid);
    if (authUid.startsWith('mock_') && !isMockAuthAllowed()) {
      return null;
    }
    return authUid;
  }
  const candidateUid = typeof data?.userId === 'string' ? data.userId.trim() : '';
  if (candidateUid.startsWith('mock_') && isMockAuthAllowed()) {
    return candidateUid;
  }
  return null;
}

// Çıkış Gate Token İmza Anahtarı (Production ortamında Secret Manager / Environment veya Firestore /system/api_keys'den dinamik okunur)
let cachedGateSecret = process.env.GATE_SECRET_KEY || null;

async function getGateSecretKey() {
  if (cachedGateSecret) return cachedGateSecret;
  const apiKeysRef = db.collection('system').doc('api_keys');
  try {
    const snap = await apiKeysRef.get();
    if (snap.exists && snap.data()?.gateMasterSecretKey) {
      cachedGateSecret = snap.data().gateMasterSecretKey;
      return cachedGateSecret;
    }
  } catch (e) {
    console.error('Firestore system/api_keys okuma hatası:', e);
  }

  // İlk kurulumda ortam değişkeni veya Firestore anahtarı yoksa sabit bir string yerine
  // kriptografik olarak güçlü 256-bit anahtar üretip kalıcı olarak kaydet.
  const generatedSecret = `SG_KEY_${crypto.randomBytes(32).toString('hex')}`;
  try {
    await apiKeysRef.set(
      {
        gateMasterSecretKey: generatedSecret,
        updatedBy: 'system_auto_init',
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  } catch (writeErr) {
    console.error('Firestore system/api_keys otomatik anahtar yazma hatası:', writeErr);
  }
  cachedGateSecret = generatedSecret;
  return cachedGateSecret;
}

/**
 * Gate Token İmzası Hesaplama (HMAC-SHA256)
 */
function calculateGateSignature(payload, secretKey) {
  const secret = secretKey || cachedGateSecret;
  if (!secret) {
    throw new Error('Gate token imza anahtarı (secretKey) tanımlı değil.');
  }
  return crypto.createHmac('sha256', secret).update(payload).digest('hex').substring(0, 16);
}

/**
 * Dinamik Zaman Damgalı Çıkış Jetonu Üretimi
 */
function generateGateToken(receiptId, statusPrefix, validDurationMinutes = 2, secretKey) {
  const secret = secretKey || cachedGateSecret;
  if (!secret) {
    throw new Error('Gate token üretimi için secretKey zorunludur.');
  }
  const now = Date.now();
  const expiresAt = now + validDurationMinutes * 60 * 1000;
  const nonce = `nc_${now}_${crypto.randomBytes(8).toString('hex')}`;
  const payloadToSign = `${receiptId}|${statusPrefix}|${now}|${expiresAt}|${nonce}`;
  const signature = calculateGateSignature(payloadToSign, secret);
  return `SG_GATE_v2|${payloadToSign}|${signature}`;
}

/**
 * EAN-13 Check Digit (Modulo-10) Doğrulaması
 */
function validateEan13Checksum(barcode) {
  if (!barcode || !/^\d{13}$/.test(barcode)) return false;
  let sum = 0;
  for (let i = 0; i < 12; i++) {
    const digit = parseInt(barcode[i], 10);
    sum += (i % 2 === 0) ? digit : digit * 3;
  }
  const expectedDigit = (10 - (sum % 10)) % 10;
  const actualDigit = parseInt(barcode[12], 10);
  return expectedDigit === actualDigit;
}

/**
 * EAN-13 Terazi ve Gramajlı Barkod Çözümleme (Sunucu Güvenlik Katmanı)
 */
function parseWeighingBarcode(barcode) {
  if (!barcode || barcode.length !== 13) return null;
  const prefix = barcode.substring(0, 2);
  if (prefix !== '27' && prefix !== '28' && prefix !== '29') return null;

  const itemCode = barcode.substring(2, 7);
  const rawValue = parseInt(barcode.substring(7, 12), 10);

  if (prefix === '29') {
    if (!validateEan13Checksum(barcode)) {
      throw new functions.https.HttpsError('invalid-argument', 'Geçersiz terazi barkodu (EAN-13 kontrol hanesi hatalı).');
    }
    // Fiyat gömülü (Örn: 00150 -> 1.50 TL)
    const price = rawValue / 100.0;
    if (price < 0.50 || price > 5000.0) {
      throw new functions.https.HttpsError('invalid-argument', `Geçersiz terazi fiyatı: ${price.toFixed(2)} TL`);
    }
    return { isWeighing: true, type: 'price', itemCode, price };
  } else {
    // Gramaj gömülü (27/28) (Örn: 00500 -> 500 gr)
    const weightGrams = rawValue;
    if (weightGrams < 5 || weightGrams > 50000) {
      throw new functions.https.HttpsError('invalid-argument', `Geçersiz gramaj: ${weightGrams}g`);
    }
    return { isWeighing: true, type: 'weight', itemCode, weightGrams, weightKg: weightGrams / 1000.0 };
  }
}

async function resolveVerifiedCatalogItem(reader, clientItem, storeId) {
  const quantity = parseInt(clientItem?.quantity, 10);
  if (isNaN(quantity) || quantity <= 0 || quantity > 99) {
    throw new functions.https.HttpsError('invalid-argument', `Geçersiz ürün adeti: ${clientItem?.quantity}`);
  }

  const barcode = clientItem?.barcode || clientItem?.product?.barcode;
  const rawProductId = clientItem?.productId || clientItem?.product?.id;
  const productId = assertSafeDocId(rawProductId, 'productId');

  let productDoc = null;
  if (productId) {
    const snap = await reader.getDoc(db.collection('products').doc(productId));
    if (snap.exists) productDoc = { id: snap.id, ...snap.data() };
  }
  if (!productDoc && barcode) {
    const snap = await reader.getQuery(db.collection('products').where('barcode', '==', String(barcode)).limit(1));
    if (!snap.empty) {
      productDoc = { id: snap.docs[0].id, ...snap.docs[0].data() };
    }
  }

  const weighingInfo = parseWeighingBarcode(barcode);
  if (!productDoc && weighingInfo) {
    const snap = await reader.getQuery(
      db.collection('products').where('barcode', '==', `27${weighingInfo.itemCode}00000`).limit(1)
    );
    if (!snap.empty) {
      productDoc = { id: snap.docs[0].id, ...snap.docs[0].data() };
    }
  }

  if (!productDoc) {
    throw new functions.https.HttpsError(
      'not-found',
      `Katalogda kayıtlı olmayan ürün tespit edildi: Barkod ${barcode || productId}`
    );
  }

  let officialPrice = Number(productDoc.price || 0.0);
  let officialDiscountPrice = Number(productDoc.discountPrice || 0.0);
  if (storeId) {
    const storeInvSnap = await reader.getDoc(
      db.collection('stores').doc(storeId).collection('inventory').doc(productDoc.id)
    );
    if (storeInvSnap.exists) {
      const storeInv = storeInvSnap.data();
      if (storeInv.price !== undefined) officialPrice = Number(storeInv.price);
      if (storeInv.discountPrice !== undefined) officialDiscountPrice = Number(storeInv.discountPrice);
    }
  }

  let resolvedWeightGrams = productDoc.weightGrams ? Number(productDoc.weightGrams) : null;
  let forceScaleVerificationTag = false;
  if (weighingInfo) {
    if (weighingInfo.type === 'price') {
      const catalogPerKg = officialPrice > 0 ? officialPrice : 50.0;
      const inferredWeightGrams = Math.round((weighingInfo.price / catalogPerKg) * 1000);
      if (inferredWeightGrams < 10 || inferredWeightGrams > 35000) {
        throw new functions.https.HttpsError('invalid-argument', 'Geçersiz tartı ağırlığı (29 barkod aralığı dışı).');
      }
      if (weighingInfo.price < (catalogPerKg * 0.01)) {
        throw new functions.https.HttpsError('invalid-argument', 'Geçersiz terazi fiyatı: katalog/şube birim fiyatı ile tutarsız.');
      }
      resolvedWeightGrams = inferredWeightGrams;
      forceScaleVerificationTag = true;
      officialPrice = Math.round(weighingInfo.price * 100) / 100;
      if (officialDiscountPrice > 0 && productDoc.price > 0) {
        const discountRatio = officialDiscountPrice / Number(productDoc.price);
        officialDiscountPrice = Math.round(officialPrice * discountRatio * 100) / 100;
      } else {
        officialDiscountPrice = 0.0;
      }
    } else if (weighingInfo.type === 'weight') {
      resolvedWeightGrams = weighingInfo.weightGrams;
      officialPrice = officialPrice * weighingInfo.weightKg;
      if (officialDiscountPrice > 0) {
        officialDiscountPrice = officialDiscountPrice * weighingInfo.weightKg;
      }
    }
  }

  const hasRestrictedItem = Boolean(
    productDoc.requiresAgeCheck || productDoc.hasSecurityTag || forceScaleVerificationTag
  );
  const itemOriginalTotal = officialPrice * quantity;
  const hasDiscount = officialDiscountPrice > 0 && officialDiscountPrice < officialPrice;
  const itemSavings = hasDiscount ? (officialPrice - officialDiscountPrice) * quantity : 0.0;
  const effectiveUnitPrice = hasDiscount ? officialDiscountPrice : officialPrice;

  return {
    product: {
      id: productDoc.id,
      barcode: productDoc.barcode || barcode,
      name: productDoc.name,
      turkishName: productDoc.turkishName || productDoc.name,
      price: officialPrice,
      discountPrice: officialDiscountPrice,
      imageUrl: productDoc.imageUrl || '',
      category: productDoc.category || '',
      turkishCategory: productDoc.turkishCategory || '',
      requiresAgeCheck: Boolean(productDoc.requiresAgeCheck),
      hasSecurityTag: Boolean(productDoc.hasSecurityTag || forceScaleVerificationTag),
      isWeighted: Boolean(productDoc.isWeighted || weighingInfo),
      weightGrams: resolvedWeightGrams,
    },
    quantity,
    totalOriginalPrice: itemOriginalTotal,
    totalSavings: itemSavings,
    effectiveUnitPrice,
    hasRestrictedItem,
  };
}

async function prepareAndValidateStockUpdates(transaction, items, storeId) {
  const safeStoreId = assertSafeDocId(storeId, 'storeId');
  const requiredByProductId = new Map();
  const productNames = new Map();

  for (const item of items) {
    const pid = item?.product?.id;
    if (!pid || pid === 'gift_choco') continue;
    const safePid = assertSafeDocId(pid, 'productId');
    requiredByProductId.set(safePid, (requiredByProductId.get(safePid) || 0) + Number(item.quantity || 0));
    productNames.set(safePid, item.product.turkishName || item.product.name || safePid);
  }

  const stockUpdates = [];
  for (const [productId, requiredQty] of requiredByProductId.entries()) {
    const ref = safeStoreId
      ? db.collection('stores').doc(safeStoreId).collection('inventory').doc(productId)
      : db.collection('products').doc(productId);
    const snap = await transaction.get(ref);
    if (!snap.exists) continue;
    const rawStock = snap.data()?.stockQuantity;
    if (rawStock === undefined || rawStock === null) continue;
    const currentStock = Number(rawStock);
    if (!Number.isFinite(currentStock)) continue;
    if (currentStock < requiredQty) {
      throw new functions.https.HttpsError(
        'failed-precondition',
        `Yetersiz stok: ${productNames.get(productId)} (Mevcut: ${currentStock}, İstenen: ${requiredQty})`
      );
    }
    stockUpdates.push({ ref, nextStock: currentStock - requiredQty });
  }
  return stockUpdates;
}

/**
 * HTTPS Callable Cloud Function: checkoutCart
 * İstemcinin gönderdiği sepeti resmi ürün kataloğu ve kurallarla doğrular,
 * sunucuda toplamı hesaplar, atomik transaction ile stoğu ve puanları günceller,
 * fişi oluşturup Firestore'a kaydeder.
 */
exports.checkoutCart = functions.https.onCall(async (data, context) => {
  // 1. Kimlik Doğrulama Kontrolü (Canlı ortamda mock_ UID kabul edilmez)
  const uid = resolveAuthenticatedUid(context, data);
  if (!uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Ödeme yapmak için oturum açmanız gerekmektedir.');
  }
  enforceCallableRateLimit(`checkout:${uid}`, 20, 60 * 1000);

  // 2. Sepet ve Ödeme Yöntemi Doğrulama
  const items = data.items;
  if (!Array.isArray(items) || items.length === 0) {
    throw new functions.https.HttpsError('invalid-argument', 'Sepetinizde ürün bulunmamaktadır.');
  }

  const paymentMethod = String(data.paymentMethod || 'Kredi Kartı');
  const isWalletPayment = paymentMethod.includes('Cüzdan') || paymentMethod.includes('Wallet');
  if (!isWalletPayment) {
    throw new functions.https.HttpsError(
      'failed-precondition',
      'Kart ve ekspres ödemeler için createPaymentSession ve verifyAndCompletePayment akışı zorunludur.'
    );
  }

  const storeId = assertSafeDocId(data.storeId, 'storeId');
  const promoCode = (data.promoCode || '').trim().toUpperCase();
  const loyaltyPointsToUse = Math.max(0, parseInt(data.loyaltyPointsToUse || 0, 10));
  const cartStartTime = data.cartStartTime ? new Date(data.cartStartTime) : null;
  const isFreeGiftUnlocked = Boolean(data.isFreeGiftUnlocked);

  // 3. Resmi Ürün Kataloğu ve Mağaza Envanteri Çekimi
  const dbReader = {
    getDoc: (ref) => ref.get(),
    getQuery: (q) => q.get(),
  };
  const verifiedItems = [];
  let subtotal = 0.0;
  let totalSavings = 0.0;
  let hasRestrictedItem = false;

  for (const clientItem of items) {
    const resolved = await resolveVerifiedCatalogItem(dbReader, clientItem, storeId);
    if (resolved.hasRestrictedItem) hasRestrictedItem = true;
    subtotal += resolved.totalOriginalPrice;
    totalSavings += resolved.totalSavings;
    verifiedItems.push({
      product: resolved.product,
      quantity: resolved.quantity,
      totalOriginalPrice: resolved.totalOriginalPrice,
      totalSavings: resolved.totalSavings,
    });
  }

  // 4. Kupon Doğrulama, Tekrar Kullanım Koruması (used_coupons) ve Uygulama
  let promoDiscount = 0.0;
  let couponDocRef = null;
  let couponData = null;
  if (promoCode) {
    const couponSnap = await db.collection('coupons').doc(promoCode).get();
    if (couponSnap.exists) {
      const coupon = couponSnap.data();
      const isActive = coupon.isActive !== false;
      const minSpend = Number(coupon.minSpend || 0.0);
      const discountPercent = Number(coupon.discountPercent || 0.0);
      const maxUsage = coupon.maxUsage ? Number(coupon.maxUsage) : null;
      const maxUsagePerUser = coupon.maxUsagePerUser ? Number(coupon.maxUsagePerUser) : 1;

      if (isActive && subtotal >= minSpend && discountPercent > 0) {
        // Mükerrer Kupon Koruması: Kullanıcı bu kuponu daha önce kullandı mı?
        const usedCouponId = `${uid}_${promoCode}`;
        const usedCouponSnap = await db.collection('used_coupons').doc(usedCouponId).get();
        const userUsageCount = usedCouponSnap.exists ? Number(usedCouponSnap.data().usageCount || 0) : 0;

        if (userUsageCount >= maxUsagePerUser) {
          throw new functions.https.HttpsError(
            'failed-precondition',
            `Bu kupon kodu (${promoCode}) daha önce kullanılmıştır ve tekrar kullanılamaz.`
          );
        }

        // Toplam kupon kullanım kotası kontrolü
        if (maxUsage !== null) {
          const totalUsage = Number(coupon.usageCount || 0);
          if (totalUsage >= maxUsage) {
            throw new functions.https.HttpsError(
              'failed-precondition',
              `Bu kupon kodunun kullanım limiti (${maxUsage}) dolmuştur.`
            );
          }
        }

        promoDiscount = (subtotal - totalSavings) * (discountPercent / 100.0);
        totalSavings += promoDiscount;
        couponDocRef = couponSnap.ref;
        couponData = { usedCouponId, userUsageCount, maxUsage, promoCode };
      }
    }
  }

  // 5. Vergi ve Sadakat Puanı İndirimi
  const discountedSubtotal = Math.max(0, subtotal - totalSavings);
  const tax = Math.round(discountedSubtotal * 0.10 * 100) / 100; // %10 KDV

  let loyaltyDiscount = 0.0;
  if (loyaltyPointsToUse > 0) {
    const userDoc = await db.collection('users').doc(uid).get();
    const availablePoints = userDoc.exists ? (userDoc.data().loyaltyPoints || 0) : 0;
    if (loyaltyPointsToUse > availablePoints) {
      throw new functions.https.HttpsError('invalid-argument', 'Yetersiz sadakat puanı.');
    }
    // Her 10 puan = 1.00 TL indirim
    loyaltyDiscount = Math.min(discountedSubtotal + tax, loyaltyPointsToUse * 0.10);
  }

  const finalTotal = Math.max(0, (discountedSubtotal + tax) - loyaltyDiscount);
  const pointsEarned = Math.floor(finalTotal * 0.01);

  // 6. Ücretsiz Hediye Kampanyası Kontrolü
  if (isFreeGiftUnlocked && subtotal >= 200.0) {
    verifiedItems.push({
      product: {
        id: 'gift_choco',
        barcode: '8690637504600',
        name: 'Free Gift Chocolate',
        turkishName: 'Hediye Çikolata',
        price: 0.0,
        discountPrice: 0.0,
        category: 'Snacks',
        turkishCategory: 'Atıştırmalık',
      },
      quantity: 1,
      totalOriginalPrice: 0.0,
      totalSavings: 0.0,
    });
  }

  // 7. Kayıp Önleme Risk Skoru ve Sepet Denetimi (Basket Audit)
  let riskPoints = 0;
  const previousReceiptsSnap = await db.collection('receipts').where('userId', '==', uid).limit(5).get();
  if (previousReceiptsSnap.empty) {
    riskPoints += 30; // İlk alışveriş riski
  }
  if (finalTotal > 500.0) {
    riskPoints += 25; // Yüksek sepet tutarı riski
  }
  if (cartStartTime) {
    const elapsedSeconds = Math.floor((Date.now() - cartStartTime.getTime()) / 1000);
    const totalItemCount = verifiedItems.reduce((acc, it) => acc + it.quantity, 0);
    if (elapsedSeconds > 0 && totalItemCount > 0) {
      const secondsPerItem = elapsedSeconds / totalItemCount;
      if (secondsPerItem < 10) riskPoints += 25; // Anormal hızlı alışveriş
      else if (secondsPerItem > 300) riskPoints += 20;
    }
  }

  const randomRoll = Math.floor(Math.random() * 100);
  const triggerAudit = randomRoll < (10 + riskPoints);
  const forceAudit = triggerAudit || hasRestrictedItem;
  const auditStatus = forceAudit ? 'pending' : 'none';
  const statusPrefix = forceAudit ? 'AUDIT_REQUIRED' : 'VERIFIED_EXIT';

  // 8. Benzersiz Fiş ID ve Turnike QR Jetonu Üretimi
  const gateSecret = await getGateSecretKey();
  const receiptId = `SG-${Date.now()}-${Math.floor(Math.random() * 900) + 100}`;
  const qrData = generateGateToken(receiptId, statusPrefix, 2, gateSecret);

  const receiptData = {
    id: receiptId,
    date: admin.firestore.Timestamp.now(),
    items: verifiedItems,
    subtotal: Math.round(subtotal * 100) / 100,
    savings: Math.round(totalSavings * 100) / 100,
    tax: tax,
    totalAmount: Math.round(finalTotal * 100) / 100,
    paymentMethod: loyaltyPointsToUse > 0 ? `${paymentMethod} + Puan` : paymentMethod,
    qrData: qrData,
    userId: uid,
    storeId: storeId,
    auditStatus: auditStatus,
    loyaltyDiscount: Math.round(loyaltyDiscount * 100) / 100,
    loyaltyPointsUsed: loyaltyPointsToUse,
    isServerVerified: true,
  };

  // 9. Atomik Firestore Transaction (Tüm okumalar yazmalardan önce: Stok Kontrolü + Kullanıcı Bakiyesi/Puanı + Fiş Kaydı)
  await db.runTransaction(async (transaction) => {
    const stockUpdates = await prepareAndValidateStockUpdates(transaction, verifiedItems, storeId);

    const userRef = db.collection('users').doc(uid);
    const userDoc = await transaction.get(userRef);

    let userUpdates = null;
    if (userDoc.exists) {
      const userData = userDoc.data();
      const currentBalance = Number(userData.balance || 0.0);
      const currentPoints = Number(userData.loyaltyPoints || 0);

      if (currentBalance < finalTotal) {
        throw new functions.https.HttpsError(
          'failed-precondition',
          `Yetersiz cüzdan bakiyesi. Gerekli: ${finalTotal.toFixed(2)} TL, Mevcut: ${currentBalance.toFixed(2)} TL`
        );
      }

      const updatedBalance = Math.max(0, Math.round((currentBalance - finalTotal) * 100) / 100);
      const updatedPoints = Math.max(0, currentPoints - loyaltyPointsToUse + pointsEarned);

      userUpdates = {
        loyaltyPoints: updatedPoints,
        balance: updatedBalance,
      };
    } else if (finalTotal > 0) {
      throw new functions.https.HttpsError('not-found', 'Kullanıcı cüzdan hesabı bulunamadı.');
    }

    for (const update of stockUpdates) {
      transaction.update(update.ref, { stockQuantity: update.nextStock });
    }

    if (userUpdates) {
      transaction.update(userRef, userUpdates);
    }

    const receiptRef = db.collection('receipts').doc(receiptId);
    transaction.set(receiptRef, receiptData);

    // 9.4. Mükerrer Kupon Koruması: used_coupons atomik kayıt
    if (couponData && couponDocRef) {
      const usedCouponRef = db.collection('used_coupons').doc(couponData.usedCouponId);
      transaction.set(usedCouponRef, {
        uid: uid,
        promoCode: couponData.promoCode,
        usageCount: couponData.userUsageCount + 1,
        lastUsedAt: admin.firestore.FieldValue.serverTimestamp(),
        receiptId: receiptId,
      }, { merge: true });

      // Toplam kupon kullanım sayacını artır
      if (couponData.maxUsage !== null) {
        transaction.update(couponDocRef, {
          usageCount: admin.firestore.FieldValue.increment(1),
        });
      }
    }
  });

  return {
    success: true,
    receipt: {
      ...receiptData,
      date: new Date().toISOString(),
    },
  };
});

/**
 * Kullanıcının Admin Yetkisini Doğrulama
 */
async function verifyAdmin(context) {
  const uid = context.auth ? context.auth.uid : null;
  if (!uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Bu işlem için oturum açmanız gerekmektedir.');
  }

  // 1. Custom Claims kontrolü
  if (context.auth.token && context.auth.token.role === 'admin') {
    return { uid, email: context.auth.token.email, role: 'admin' };
  }

  // 2. Firestore dokümanı kontrolü
  const userDoc = await db.collection('users').doc(uid).get();
  if (!userDoc.exists) {
    throw new functions.https.HttpsError('permission-denied', 'Kullanıcı profili bulunamadı.');
  }

  const role = userDoc.data().role;
  const email = userDoc.data().email || (context.auth.token ? context.auth.token.email : 'admin');
  if (role === 'admin') {
    return { uid, email, role };
  }

  throw new functions.https.HttpsError('permission-denied', 'Bu işlem için Admin yetkisi gereklidir.');
}

/**
 * Operasyonel Denetim Günlüğü Kaydetme (Audit Log)
 * Kurcalanamaz şekilde kimin ne yaptığını audit_logs koleksiyonuna yazar.
 */
async function recordAuditLog(adminInfo, action, targetId, details) {
  try {
    await db.collection('audit_logs').add({
      adminUid: adminInfo.uid,
      adminEmail: adminInfo.email || 'bilinmiyor',
      adminRole: adminInfo.role,
      action: action,
      targetId: String(targetId),
      details: details || {},
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  } catch (err) {
    console.error('Audit log kaydı oluşturulamadı:', err);
  }
}

/**
 * Personel / müdür / yönetici yetkisini doğrulama.
 * Denetim kaydı gibi operasyonel işlemler için kullanılır.
 */
async function verifyStaffOrAdmin(context) {
  const uid = context.auth ? context.auth.uid : null;
  if (!uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Bu işlem için oturum açmanız gerekmektedir.');
  }

  const allowedRoles = ['admin', 'manager', 'staff'];
  const tokenRole = context.auth.token ? context.auth.token.role : null;
  const email = context.auth.token ? context.auth.token.email : 'bilinmiyor';

  if (allowedRoles.includes(tokenRole)) {
    return { uid, email, role: tokenRole };
  }

  const userDoc = await db.collection('users').doc(uid).get();
  const role = userDoc.exists ? userDoc.data().role : null;
  if (allowedRoles.includes(role)) {
    return { uid, email: userDoc.data().email || email, role };
  }

  throw new functions.https.HttpsError('permission-denied', 'Bu işlem için yetkili personel hesabı gereklidir.');
}

// Callable fonksiyonlar için basit bellek içi istek sınırlayıcı.
// Amaç, kötü niyetli veya hatalı istemcilerin log koleksiyonunu şişirmesini önlemektir.
const callableRateBuckets = new Map();

function enforceCallableRateLimit(key, limit, windowMs) {
  const now = Date.now();
  const bucket = callableRateBuckets.get(key);

  if (!bucket || now - bucket.start >= windowMs) {
    callableRateBuckets.set(key, { start: now, count: 1 });
    return;
  }

  bucket.count += 1;
  if (bucket.count > limit) {
    throw new functions.https.HttpsError(
      'resource-exhausted',
      'Çok fazla istek gönderildi. Lütfen kısa bir süre sonra tekrar deneyin.'
    );
  }
}

// Audit log detaylarında hassas alanları ve aşırı büyük değerleri ayıklar.
function sanitizeAuditDetails(details) {
  if (!details || typeof details !== 'object') return {};

  const blockedKeyPattern = /password|secret|token|api[_-]?key|authorization/i;
  const clean = {};

  Object.entries(details).slice(0, 20).forEach(([key, value]) => {
    if (blockedKeyPattern.test(key)) return;

    if (value === null || ['string', 'number', 'boolean'].includes(typeof value)) {
      clean[key] = typeof value === 'string' ? value.slice(0, 500) : value;
    } else if (Array.isArray(value)) {
      clean[key] = value.slice(0, 20).map((item) => String(item).slice(0, 120));
    } else if (typeof value === 'object') {
      clean[key] = JSON.stringify(value).slice(0, 800);
    }
  });

  return clean;
}

/**
 * HTTPS Callable Cloud Function: logAdminAction
 * İstemciden gelen operasyonel olayları (CSV dışa aktarma, toplu işlem,
 * veri görüntüleme) denetim günlüğüne kaydeder.
 */
exports.logAdminAction = functions.https.onCall(async (data, context) => {
  const adminInfo = await verifyStaffOrAdmin(context);
  enforceCallableRateLimit(`log:${adminInfo.uid}`, 60, 60 * 1000);

  const { action, targetId, details } = data || {};
  if (!action || typeof action !== 'string' || action.trim().length === 0 || action.length > 80) {
    throw new functions.https.HttpsError('invalid-argument', 'Geçersiz denetim aksiyonu.');
  }

  const normalizedAction = action.trim().toUpperCase().replace(/\s+/g, '_');
  await recordAuditLog(
    adminInfo,
    normalizedAction,
    targetId || 'unknown',
    sanitizeAuditDetails(details)
  );

  return { success: true };
});

/**
 * HTTPS Callable Cloud Function: adminProcessRefund
 * İade taleplerini güvenli şekilde onaylar veya reddeder.
 * Onay durumunda kullanıcının cüzdan bakiyesini atomik transaction ile artırır
 * ve denetim kaydını (Audit Log) oluşturur.
 */
exports.adminProcessRefund = functions.https.onCall(async (data, context) => {
  const adminInfo = await verifyAdmin(context);
  enforceCallableRateLimit(`refund:${adminInfo.uid}`, 30, 60 * 1000);

  const { requestId, action, adminNotes } = data || {};
  if (!requestId || !action || !['approve', 'reject'].includes(action)) {
    throw new functions.https.HttpsError('invalid-argument', 'Geçersiz iade parametreleri.');
  }

  if (action === 'reject' && (!adminNotes || !adminNotes.trim())) {
    throw new functions.https.HttpsError('invalid-argument', 'İade reddedilirken red sebebi belirtilmelidir.');
  }

  const reqRef = db.collection('refund_requests').doc(requestId);

  let refundAmount = 0.0;
  let targetUserId = '';

  await db.runTransaction(async (transaction) => {
    const reqDoc = await transaction.get(reqRef);
    if (!reqDoc.exists) {
      throw new functions.https.HttpsError('not-found', 'İade talebi bulunamadı.');
    }

    const reqData = reqDoc.data();
    if (reqData.status !== 'pending') {
      throw new functions.https.HttpsError('failed-precondition', `Bu talep zaten '${reqData.status}' durumundadır.`);
    }

    targetUserId = reqData.userId;

    if (action === 'approve') {
      const userRef = db.collection('users').doc(targetUserId);
      const userDoc = await transaction.get(userRef);
      if (!userDoc.exists) {
        throw new functions.https.HttpsError('not-found', 'İade yapılacak kullanıcı bulunamadı.');
      }

      // Orijinal fişten ürün fiyatını, adedini ve mükerrer iade sınırını doğrula
      const receiptRef = db.collection('receipts').doc(reqData.receiptId);
      const receiptDoc = await transaction.get(receiptRef);
      if (!receiptDoc.exists) {
        throw new functions.https.HttpsError('not-found', 'İadeye ait orijinal fiş bulunamadı.');
      }

      const receipt = receiptDoc.data();
      if (receipt.userId && receipt.userId !== targetUserId) {
        throw new functions.https.HttpsError('permission-denied', 'Fiş sahibi ile iade talebi sahibi uyuşmuyor.');
      }

      const targetItem = (receipt.items || []).find((it) => it.product && it.product.id === reqData.productId);
      if (!targetItem || !targetItem.product) {
        throw new functions.https.HttpsError('not-found', 'Talep edilen ürün fiş içinde bulunamadı.');
      }

      const requestedQty = Number(reqData.quantity || 1);
      const purchasedQty = Number(targetItem.quantity || 1);
      if (isNaN(requestedQty) || requestedQty <= 0 || requestedQty > purchasedQty) {
        throw new functions.https.HttpsError('invalid-argument', 'İade adedi satın alınan adedi aşamaz.');
      }

      const priorApprovedSnap = await transaction.get(
        db.collection('refund_requests')
          .where('receiptId', '==', reqData.receiptId)
          .where('productId', '==', reqData.productId)
          .where('status', '==', 'approved')
      );
      let alreadyRefundedQty = 0;
      priorApprovedSnap.forEach((docSnap) => {
        alreadyRefundedQty += Number(docSnap.data().quantity || 0);
      });
      if (alreadyRefundedQty + requestedQty > purchasedQty) {
        throw new functions.https.HttpsError(
          'failed-precondition',
          'Bu ürün için daha önce onaylanmış iadelerle birlikte satın alınan adet aşılamaz.'
        );
      }

      const prodDiscount = Number(targetItem.product.discountPrice || 0);
      const prodBase = Number(targetItem.product.price || 0);
      const unitPrice = prodDiscount > 0 ? prodDiscount : prodBase;
      refundAmount = Math.round(unitPrice * requestedQty * 100) / 100;

      const currentBalance = Number(userDoc.data().balance || 0);
      transaction.update(userRef, {
        balance: Math.round((currentBalance + refundAmount) * 100) / 100,
      });

      transaction.update(reqRef, {
        status: 'approved',
        adminNotes: adminNotes || '',
        refundedAmount: refundAmount,
        refundAmount: refundAmount,
        processedBy: adminInfo.email,
        processedByUid: adminInfo.uid,
        processedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    } else {
      transaction.update(reqRef, {
        status: 'rejected',
        adminNotes: adminNotes,
        rejectionReason: adminNotes,
        processedBy: adminInfo.email,
        processedByUid: adminInfo.uid,
        processedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  });

  // Operasyonel Denetim Günlüğü Kaydet
  await recordAuditLog(adminInfo, `REFUND_${action.toUpperCase()}`, requestId, {
    action,
    userId: targetUserId,
    refundAmount: action === 'approve' ? refundAmount : 0,
    adminNotes: adminNotes || '',
  });

  return {
    success: true,
    action,
    refundAmount,
    message: action === 'approve' 
      ? `İade başarıyla onaylandı ve ${refundAmount.toFixed(2)} TL bakiye yüklendi.`
      : 'İade talebi reddedildi.',
  };
});

/**
 * HTTPS Callable Cloud Function: adminUpdateProduct
 * Ürün kataloğunu ve şube envanterini doğrular, günceller ve Audit Log yazar.
 */
exports.adminUpdateProduct = functions.https.onCall(async (data, context) => {
  const adminInfo = await verifyAdmin(context);
  enforceCallableRateLimit(`prod_upd:${adminInfo.uid}`, 60, 60 * 1000);

  const { productData, storeId } = data;
  if (!productData || !productData.id || !productData.barcode || !productData.name) {
    throw new functions.https.HttpsError('invalid-argument', 'Eksik veya hatalı ürün parametreleri.');
  }

  const price = Number(productData.price || 0);
  if (price < 0) {
    throw new functions.https.HttpsError('invalid-argument', 'Ürün fiyatı negatif olamaz.');
  }

  const productId = productData.id;
  const batch = db.batch();

  // İndirim yoksa alan `null` olarak yazılır. Eski kayıtlarda 0 değeri
  // "indirim var" gibi yorumlanabildiği için pozitif olmayan değerler yok sayılır.
  const rawDiscountPrice = Number(productData.discountPrice || 0);
  const discountPrice = rawDiscountPrice > 0 ? rawDiscountPrice : null;

  // Genel ürün kataloğu
  const prodRef = db.collection('products').doc(productId);
  batch.set(prodRef, {
    id: productId,
    barcode: productData.barcode,
    name: productData.name,
    turkishName: productData.turkishName || productData.name,
    description: productData.description || '',
    turkishDescription: productData.turkishDescription || '',
    price: price,
    costPrice: Number(productData.costPrice || 0),
    discountPrice: discountPrice,
    category: productData.category || 'General',
    turkishCategory: productData.turkishCategory || 'Genel',
    imageUrl: productData.imageUrl || '',
    stockQuantity: Number(productData.stockQuantity || 0),
    requiresAgeCheck: Boolean(productData.requiresAgeCheck),
    hasSecurityTag: Boolean(productData.hasSecurityTag),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedBy: adminInfo.email,
  }, { merge: true });

  // Şube içi envanter (varsa)
  if (storeId) {
    const invRef = db.collection('stores').doc(storeId).collection('inventory').doc(productId);
    batch.set(invRef, {
      price: price,
      costPrice: Number(productData.costPrice || 0),
      discountPrice: discountPrice,
      stockQuantity: Number(productData.stockQuantity || 0),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedBy: adminInfo.email,
    }, { merge: true });
  }

  await batch.commit();

  await recordAuditLog(adminInfo, 'PRODUCT_UPDATED', productId, {
    name: productData.name,
    barcode: productData.barcode,
    price,
    storeId: storeId || 'global',
  });

  return { success: true, productId };
});

/**
 * HTTPS Callable Cloud Function: adminSaveStore
 * Şube bilgileri ve reyon haritası (mapLayout) güncellemelerini işler ve Audit Log yazar.
 */
exports.adminSaveStore = functions.https.onCall(async (data, context) => {
  const adminInfo = await verifyAdmin(context);
  enforceCallableRateLimit(`store_save:${adminInfo.uid}`, 30, 60 * 1000);

  const { storeData } = data || {};
  if (!storeData || !storeData.id || !storeData.name) {
    throw new functions.https.HttpsError('invalid-argument', 'Geçersiz şube parametreleri.');
  }

  const storeId = String(storeData.id).trim();
  const storeRef = db.collection('stores').doc(storeId);

  const sanitizedStore = {
    id: storeId,
    name: String(storeData.name).trim().slice(0, 120),
    address: String(storeData.address || '').trim().slice(0, 300),
    latitude: Number(storeData.latitude || 0),
    longitude: Number(storeData.longitude || 0),
    radiusInMeters: Number(storeData.radiusInMeters || 50),
    isActive: storeData.isActive !== false,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedBy: adminInfo.email,
  };
  if (storeData.phone !== undefined) {
    sanitizedStore.phone = String(storeData.phone).trim().slice(0, 40);
  }
  if (storeData.openingHours !== undefined) {
    sanitizedStore.openingHours = String(storeData.openingHours).trim().slice(0, 120);
  }
  if (storeData.mapLayout && typeof storeData.mapLayout === 'object') {
    sanitizedStore.mapLayout = storeData.mapLayout;
  }

  await storeRef.set(sanitizedStore, { merge: true });

  await recordAuditLog(adminInfo, 'STORE_SAVED', storeId, {
    name: storeData.name,
    address: storeData.address,
    hasMapLayout: Boolean(storeData.mapLayout),
  });

  return { success: true, storeId };
});

/**
 * Auth Trigger: onUserCreated
 * Yeni kullanıcı kaydolduğunda tetiklenir.
 * Kullanıcıya başlangıç rolünü atar ve Firebase Custom Claims olarak JWT belirtecine mühürler.
 */
exports.onUserCreated = functions.auth.user().onCreate(async (user) => {
  const email = (user.email || '').toLowerCase().trim();
  let initialRole = 'customer';

  // Yalnızca sistem tarafından tanımlanmış kurumsal hesaplar için başlangıç rolü
  if (email === 'admin@scanandgo.com') {
    initialRole = 'admin';
  } else if (email === 'staff@scanandgo.com') {
    initialRole = 'staff';
  } else if (email === 'manager@scanandgo.com') {
    initialRole = 'manager';
  }

  // 1. Firebase Auth Custom Claims Mühürleme
  await admin.auth().setCustomUserClaims(user.uid, {
    role: initialRole,
  });

  // 2. Firestore Kullanıcı Dokümanı Oluşturma / Güncelleme
  const userRef = db.collection('users').doc(user.uid);
  const userDoc = await userRef.get();

  if (!userDoc.exists) {
    await userRef.set({
      uid: user.uid,
      email: email,
      displayName: user.displayName || email.split('@')[0],
      role: initialRole,
      balance: 0.0,
      loyaltyPoints: 0,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  } else {
    await userRef.set({
      role: initialRole,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
  }

  console.log(`[onUserCreated] Kullanıcı ${user.uid} (${email}) için '${initialRole}' rolü Custom Claims olarak atandı.`);
  return { uid: user.uid, role: initialRole };
});

/**
 * HTTPS Callable Cloud Function: setUserRole
 * Sadece Admin rolüne sahip kullanıcılar tarafından çağrılabilir.
 * Hedef kullanıcının rolünü Firebase Custom Claims ve Firestore üzerinde günceller.
 */
exports.setUserRole = functions.https.onCall(async (data, context) => {
  const adminInfo = await verifyAdmin(context);
  enforceCallableRateLimit(`set_role:${adminInfo.uid}`, 20, 60 * 1000);

  const { targetUid, newRole } = data || {};
  if (!targetUid || typeof targetUid !== 'string') {
    throw new functions.https.HttpsError('invalid-argument', 'Geçerli bir targetUid gereklidir.');
  }

  const validRoles = ['admin', 'manager', 'staff', 'customer'];
  if (!newRole || !validRoles.includes(newRole)) {
    throw new functions.https.HttpsError(
      'invalid-argument',
      `Geçersiz rol. Kabul edilen roller: ${validRoles.join(', ')}`
    );
  }

  // Kendini adminlikten çıkarmaya karşı koruma (en az bir admin kalmalı)
  if (targetUid === adminInfo.uid && newRole !== 'admin') {
    throw new functions.https.HttpsError(
      'failed-precondition',
      'Kendi admin yetkinizi kaldıramazsınız.'
    );
  }

  // 1. Custom Claims güncelle
  await admin.auth().setCustomUserClaims(targetUid, {
    role: newRole,
  });

  // 2. Firestore dokümanını güncelle
  const userRef = db.collection('users').doc(targetUid);
  await userRef.set({
    role: newRole,
    roleUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
    roleUpdatedBy: adminInfo.email,
  }, { merge: true });

  // 3. Denetim Günlüğü Kaydet
  await recordAuditLog(adminInfo, 'USER_ROLE_CHANGED', targetUid, {
    newRole,
    targetUid,
  });

  console.log(`[setUserRole] Admin (${adminInfo.email}), ${targetUid} kullanıcısının rolünü '${newRole}' olarak değiştirdi.`);
  return { success: true, targetUid, newRole };
});

/**
 * HTTPS Callable Cloud Function: syncUserClaims
 * Admin tarafından çağrılır. Mevcut Firestore users koleksiyonundaki tüm kullanıcıların
 * rollerini Firebase Auth Custom Claims ile senkronize eder.
 */
exports.syncUserClaims = functions.https.onCall(async (data, context) => {
  const adminInfo = await verifyAdmin(context);

  const snapshot = await db.collection('users').get();
  let updatedCount = 0;
  let skippedCount = 0;

  for (const doc of snapshot.docs) {
    const userData = doc.data();
    const uid = doc.id;
    const role = userData.role || 'customer';

    try {
      await admin.auth().setCustomUserClaims(uid, { role });
      updatedCount++;
    } catch (err) {
      console.warn(`[syncUserClaims] UID ${uid} güncellenemedi:`, err.message);
      skippedCount++;
    }
  }

  await recordAuditLog(adminInfo, 'ROLES_SYNCED_TO_CLAIMS', 'system', {
    totalScanned: snapshot.size,
    updatedCount,
    skippedCount,
  });

  return { success: true, updatedCount, skippedCount, total: snapshot.size };
});

/**
 * HTTPS Callable Cloud Function: renewGateToken
 * Süresi dolmuş turnike geçiş QR kodunu istemcide anahtar açığı yaratmadan,
 * güvenli bir şekilde sunucuda yeniden üretir ve imzalar.
 */
exports.renewGateToken = functions.https.onCall(async (data, context) => {
  const uid = resolveAuthenticatedUid(context, data);
  if (!uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Token yenilemek için oturum açmanız gerekmektedir.');
  }
  enforceCallableRateLimit(`renew_gate:${uid}`, 20, 60 * 1000);

  const receiptId = (data?.receiptId || '').trim();
  if (!receiptId) {
    throw new functions.https.HttpsError('invalid-argument', 'Geçerli bir receiptId parametresi gereklidir.');
  }

  const receiptRef = db.collection('receipts').doc(receiptId);
  const receiptDoc = await receiptRef.get();
  if (!receiptDoc.exists) {
    throw new functions.https.HttpsError('not-found', 'Fiş kaydı bulunamadı.');
  }

  const receipt = receiptDoc.data();
  const isOwner = receipt.userId === uid;
  let isStaffOrAdmin = ['staff', 'admin', 'manager'].includes(context.auth?.token?.role);
  if (!isOwner && !isStaffOrAdmin && context.auth?.uid) {
    const userDoc = await db.collection('users').doc(context.auth.uid).get();
    const dbRole = userDoc.exists ? userDoc.data()?.role : null;
    isStaffOrAdmin = ['staff', 'admin', 'manager'].includes(dbRole);
  }

  if (!isOwner && !isStaffOrAdmin) {
    throw new functions.https.HttpsError('permission-denied', 'Bu fişin geçiş kodunu yenileme yetkiniz bulunmamaktadır.');
  }

  // Güvenlik kuralları: Denetim bekleyen fiş asla VERIFIED_EXIT'e çevrilemez!
  const statusPrefix = receipt.auditStatus === 'pending' ? 'AUDIT_REQUIRED' : 'VERIFIED_EXIT';
  const gateSecret = await getGateSecretKey();
  const newQrData = generateGateToken(receiptId, statusPrefix, 2, gateSecret);

  await receiptRef.update({
    qrData: newQrData,
    lastTokenRenewedAt: admin.firestore.FieldValue.serverTimestamp(),
    renewedBy: uid,
  });

  return {
    success: true,
    receiptId: receiptId,
    qrData: newQrData,
    auditStatus: receipt.auditStatus,
  };
});

/**
 * HTTPS Callable Cloud Function: topUpWallet
 * Cüzdan bakiye yüklemesini istemci manipülasyonuna kapatarak
 * sunucu tarafında atomik transaction ile gerçekleştirir.
 */
exports.topUpWallet = functions.https.onCall(async (data, context) => {
  if (!isMockAuthAllowed()) {
    throw new functions.https.HttpsError(
      'failed-precondition',
      'Doğrudan bakiye yükleme canlı ortamda devre dışıdır. Lütfen createPaymentSession (purpose: wallet_topup) ve verifyAndCompletePayment akışını kullanın.'
    );
  }

  const uid = resolveAuthenticatedUid(context, data);
  if (!uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Bakiye yüklemek için oturum açmanız gerekmektedir.');
  }
  enforceCallableRateLimit(`topup:${uid}`, 10, 60 * 1000);

  const rawAmount = Number(data?.amount || 0);
  const amount = Math.round(rawAmount * 100) / 100;
  if (isNaN(amount) || amount <= 0 || amount > 5000.0) {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'Geçersiz bakiye yükleme tutarı. Tutar 1.00 TL ile 5,000.00 TL arasında olmalıdır.'
    );
  }

  const userRef = db.collection('users').doc(uid);
  let updatedBalance = 0.0;

  await db.runTransaction(async (transaction) => {
    const userDoc = await transaction.get(userRef);
    if (!userDoc.exists) {
      throw new functions.https.HttpsError('not-found', 'Kullanıcı hesabı bulunamadı.');
    }

    const currentBalance = Number(userDoc.data().balance || 0.0);
    updatedBalance = Math.round((currentBalance + amount) * 100) / 100;

    transaction.update(userRef, {
      balance: updatedBalance,
      lastTopUpAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  });

  return {
    success: true,
    addedAmount: amount,
    newBalance: updatedBalance,
  };
});

/**
 * HTTPS Callable Cloud Function: consumeGateToken
 * Turnike geçiş QR kodunu sunucuda kriptografik HMAC-SHA256 + süre kontrolünden geçirir
 * ve `consumed_gate_tokens/{nonce}` koleksiyonuna Admin SDK ile atomik transaction
 * yazarak tüm turnikelerde merkezi Replay-Attack koruması sağlar.
 */
exports.consumeGateToken = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Turnike doğrulaması için oturum açmanız gerekmektedir.');
  }

  let role = context.auth.token?.role;
  if (!role) {
    const userDoc = await db.collection('users').doc(context.auth.uid).get();
    role = userDoc.exists ? userDoc.data().role : 'customer';
  }
  if (!['admin', 'staff', 'manager'].includes(role)) {
    throw new functions.https.HttpsError('permission-denied', 'Bu işlem için mağaza personeli veya yönetici yetkisi gereklidir.');
  }
  enforceCallableRateLimit(`consume_gate:${context.auth.uid}`, 120, 60 * 1000);

  const qrData = String(data?.qrData || '').trim();
  const markAsConsumed = data?.markAsConsumed !== false;
  if (!qrData) {
    throw new functions.https.HttpsError('invalid-argument', 'Geçerli bir QR verisi gereklidir.');
  }

  const parts = qrData.split('|');
  if (parts.length !== 7 || parts[0] !== 'SG_GATE_v2') {
    return {
      valid: false,
      status: 'malformedFormat',
      errorMessage: 'Geçersiz veya sunucu dışı QR kod biçimi.',
    };
  }

  const receiptId = parts[1];
  const statusPrefix = parts[2];
  const issuedAtStr = parts[3];
  const expiryStr = parts[4];
  const nonce = parts[5];
  const scannedSignature = parts[6];

  const gateSecret = await getGateSecretKey();
  const rawPayload = `${receiptId}|${statusPrefix}|${issuedAtStr}|${expiryStr}|${nonce}`;
  const expectedSignature = calculateGateSignature(rawPayload, gateSecret);

  if (scannedSignature !== expectedSignature) {
    return {
      valid: false,
      status: 'invalidSignature',
      receiptId,
      errorMessage: 'Güvenlik imzası geçersiz! Kod üzerinde oynanmış veya sahte olabilir.',
    };
  }

  const expiry = parseInt(expiryStr, 10) || 0;
  if (Date.now() > expiry) {
    return {
      valid: false,
      status: 'expired',
      receiptId,
      expiry,
      errorMessage: 'Bu geçiş kodunun süresi dolmuş. Lütfen kodu yenileyin.',
    };
  }

  const tokenRef = db.collection('consumed_gate_tokens').doc(nonce);
  let alreadyConsumed = false;

  await db.runTransaction(async (transaction) => {
    const tokenSnap = await transaction.get(tokenRef);
    if (tokenSnap.exists) {
      alreadyConsumed = true;
      return;
    }
    if (markAsConsumed) {
      transaction.set(tokenRef, {
        nonce,
        receiptId,
        statusPrefix,
        consumedBy: context.auth.uid,
        consumedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  });

  if (alreadyConsumed) {
    return {
      valid: false,
      status: 'alreadyConsumed',
      receiptId,
      nonce,
      errorMessage: 'Bu geçiş kodu daha önce kullanılmış! (Merkezi Replay-Attack koruması).',
    };
  }

  return {
    valid: true,
    status: 'valid',
    receiptId,
    statusPrefix,
    expiry,
    nonce,
  };
});

async function computeAuthoritativeSharedCartOrder(reader, cart, uid) {
  const memberIds = Array.isArray(cart.memberIds) ? cart.memberIds : [];
  const paymentsMap = { ...(cart.payments || {}) };

  const isMember =
    memberIds.includes(uid) ||
    cart.creatorId === uid ||
    cart.createdBy === uid ||
    Boolean(paymentsMap[uid]);
  if (!isMember) {
    throw new functions.https.HttpsError('permission-denied', 'Bu ortak sepete erişim yetkiniz yok.');
  }
  if (paymentsMap[uid]?.status === 'paid') {
    throw new functions.https.HttpsError('failed-precondition', 'Kişisel ödeme payınız zaten ödenmiş.');
  }

  const rawItems = Array.isArray(cart.items) ? cart.items : [];
  if (rawItems.length === 0) {
    throw new functions.https.HttpsError('failed-precondition', 'Ortak sepette doğrulanacak ürün bulunmamaktadır.');
  }

  const storeId = assertSafeDocId(cart.storeId, 'storeId');
  const verifiedItems = [];
  const personalSubtotals = {};
  let subtotal = 0.0;
  let totalSavings = 0.0;
  let hasRestrictedItem = false;

  for (const it of rawItems) {
    const resolved = await resolveVerifiedCatalogItem(reader, it, storeId);
    if (resolved.hasRestrictedItem) hasRestrictedItem = true;
    subtotal += resolved.totalOriginalPrice;
    totalSavings += resolved.totalSavings;

    const addedBy = String(it.addedBy || cart.creatorId || uid);
    personalSubtotals[addedBy] = (personalSubtotals[addedBy] || 0.0) + (resolved.effectiveUnitPrice * resolved.quantity);

    verifiedItems.push({
      product: resolved.product,
      quantity: resolved.quantity,
      totalOriginalPrice: resolved.totalOriginalPrice,
      totalSavings: resolved.totalSavings,
      addedBy: it.addedBy || null,
    });
  }

  const discounted = Math.max(0, subtotal - totalSavings);
  const tax = Math.round(discounted * 0.10 * 100) / 100;
  const cartTotal = Math.max(0, Math.round((discounted + tax) * 100) / 100);

  const splitType = String(cart.splitType || 'equal').toLowerCase();
  const participantIds = memberIds.length > 0 ? memberIds : Object.keys(paymentsMap);
  const memberCount = Math.max(1, participantIds.length);
  let shareAmount = 0.0;
  if (splitType === 'single') {
    const payerId = cart.creatorId || uid;
    shareAmount = uid === payerId ? cartTotal : 0.0;
  } else if (splitType === 'equal') {
    shareAmount = Math.round((cartTotal / memberCount) * 100) / 100;
  } else {
    const totalPersonalSubtotal = Object.values(personalSubtotals).reduce((acc, val) => acc + val, 0);
    const mySubtotal = personalSubtotals[uid] || 0;
    const ratio = totalPersonalSubtotal > 0 ? (mySubtotal / totalPersonalSubtotal) : (1.0 / memberCount);
    shareAmount = Math.round((cartTotal * ratio) * 100) / 100;
  }

  return {
    verifiedItems,
    subtotal: Math.round(subtotal * 100) / 100,
    totalSavings: Math.round(totalSavings * 100) / 100,
    tax,
    cartTotal,
    shareAmount,
    storeId,
    hasRestrictedItem,
    paymentsMap,
  };
}

/**
 * HTTPS Callable Cloud Function: paySharedCartShare
 * Ortak sepette (Shared Cart) kullanıcının kişisel payını sunucuda doğrular;
 * cüzdan veya doğrulanmış PSP oturumu (paymentSessionId) ile bakiyeyi/oturumu tüketir,
 * stoğu atomik düşer ve imzalı SG_GATE_v2 fiş üretir.
 */
exports.paySharedCartShare = functions.https.onCall(async (data, context) => {
  const uid = resolveAuthenticatedUid(context, data);
  if (!uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Ödeme yapmak için oturum açmanız gerekmektedir.');
  }
  enforceCallableRateLimit(`shared_pay:${uid}`, 15, 60 * 1000);

  const sharedCartId = assertSafeDocId(data?.sharedCartId, 'sharedCartId');
  const paymentMethod = String(data?.paymentMethod || 'Credit Card').trim();
  const paymentSessionId = assertSafeDocId(data?.paymentSessionId, 'paymentSessionId');
  if (!sharedCartId) {
    throw new functions.https.HttpsError('invalid-argument', 'Geçerli bir sharedCartId gereklidir.');
  }

  const cartRef = db.collection('shared_carts').doc(sharedCartId);
  const gateSecret = await getGateSecretKey();
  const receiptId = `SG-${Date.now()}-${Math.floor(Math.random() * 900) + 100}`;
  let receiptData = null;

  await db.runTransaction(async (transaction) => {
    const cartDoc = await transaction.get(cartRef);
    if (!cartDoc.exists) {
      throw new functions.https.HttpsError('not-found', 'Ortak sepet bulunamadı.');
    }

    const cart = cartDoc.data();
    const txReader = {
      getDoc: (ref) => transaction.get(ref),
      getQuery: (q) => transaction.get(q),
    };
    const sharedOrder = await computeAuthoritativeSharedCartOrder(txReader, cart, uid);
    const {
      verifiedItems,
      subtotal,
      totalSavings,
      tax,
      shareAmount,
      storeId,
      hasRestrictedItem,
      paymentsMap,
    } = sharedOrder;

    const isWalletPayment = paymentMethod.includes('Cüzdan') || paymentMethod.includes('Wallet');
    const userRef = db.collection('users').doc(uid);
    let updatedWalletBalance = null;
    let paySessionRef = null;

    if (!isWalletPayment && shareAmount > 0) {
      if (!paymentSessionId) {
        throw new functions.https.HttpsError(
          'failed-precondition',
          'Cüzdan dışı ortak sepet ödemelerinde doğrulanmış paymentSessionId gereklidir.'
        );
      }
      paySessionRef = db.collection('payment_sessions').doc(paymentSessionId);
      const paySessionSnap = await transaction.get(paySessionRef);
      if (!paySessionSnap.exists) {
        throw new functions.https.HttpsError('not-found', 'Ödeme oturumu bulunamadı.');
      }
      const paySession = paySessionSnap.data() || {};
      if (paySession.uid !== uid) {
        throw new functions.https.HttpsError('permission-denied', 'Bu ödeme oturumuna erişim yetkiniz yok.');
      }
      if (paySession.status !== 'paid') {
        throw new functions.https.HttpsError('failed-precondition', 'Ödeme oturumu henüz PSP tarafından onaylanmamış.');
      }
      if (paySession.consumed === true) {
        throw new functions.https.HttpsError('failed-precondition', 'Bu ödeme oturumu daha önce kullanılmıştır.');
      }
      if (Math.round(Number(paySession.amount || 0) * 100) < Math.round(shareAmount * 100)) {
        throw new functions.https.HttpsError(
          'failed-precondition',
          'Ödeme oturumu tutarı ortak sepet payınızdan düşük.'
        );
      }
    }

    if (isWalletPayment && shareAmount > 0) {
      const userDoc = await transaction.get(userRef);
      if (!userDoc.exists) {
        throw new functions.https.HttpsError('not-found', 'Kullanıcı cüzdanı bulunamadı.');
      }
      const currentBalance = Number(userDoc.data().balance || 0);
      if (currentBalance < shareAmount) {
        throw new functions.https.HttpsError(
          'failed-precondition',
          `Yetersiz cüzdan bakiyesi. Gerekli: ${shareAmount.toFixed(2)} TL, Mevcut: ${currentBalance.toFixed(2)} TL`
        );
      }
      updatedWalletBalance = Math.round((currentBalance - shareAmount) * 100) / 100;
    }

    const stockUpdates = cart.stockDeducted
      ? []
      : await prepareAndValidateStockUpdates(transaction, verifiedItems, storeId);

    for (const update of stockUpdates) {
      transaction.update(update.ref, { stockQuantity: update.nextStock });
    }

    if (updatedWalletBalance !== null) {
      transaction.update(userRef, {
        balance: updatedWalletBalance,
      });
    }

    if (paySessionRef) {
      transaction.update(paySessionRef, {
        consumed: true,
        status: 'completed',
        receiptId,
        sharedCartId,
        consumedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }

    paymentsMap[uid] = {
      ...(paymentsMap[uid] || {}),
      amount: shareAmount,
      status: 'paid',
      paidAt: new Date().toISOString(),
    };

    const allPaid = Object.values(paymentsMap).every((val) => val && val.status === 'paid');
    transaction.update(cartRef, {
      payments: paymentsMap,
      status: allPaid ? 'completed' : 'checking_out',
      stockDeducted: true,
    });

    const forceAudit = shareAmount > 500.0 || hasRestrictedItem;
    const auditStatus = forceAudit ? 'pending' : 'none';
    const statusPrefix = forceAudit ? 'AUDIT_REQUIRED' : 'VERIFIED_EXIT';
    const qrData = generateGateToken(receiptId, statusPrefix, 2, gateSecret);

    receiptData = {
      id: receiptId,
      date: admin.firestore.Timestamp.now(),
      items: verifiedItems,
      subtotal,
      savings: totalSavings,
      tax,
      totalAmount: shareAmount,
      paymentMethod: `${paymentMethod} (Grup Ödemesi)`,
      paymentSessionId: paymentSessionId || null,
      qrData,
      userId: uid,
      storeId: storeId,
      auditStatus,
      isServerVerified: true,
    };

    transaction.set(db.collection('receipts').doc(receiptId), receiptData);
  });

  return {
    success: true,
    receipt: {
      ...receiptData,
      date: new Date().toISOString(),
    },
  };
});

// ============================================================================
// ÖDEME SAĞLAYICILARI (Stripe, iyzico, PayTR) + APPLE PAY & GOOGLE PAY
// ============================================================================

function maskSecretValue(val) {
  const s = String(val || '').trim();
  if (!s) return '';
  if (s.length <= 8) return '••••••••';
  return `${s.slice(0, 6)}••••${s.slice(-4)}`;
}

async function getPaymentGatewaysPublicConfig() {
  const defaults = {
    defaultProvider: 'stripe',
    stripe: { enabled: true, mode: 'sandbox', publishableKey: '', label: 'Stripe' },
    iyzico: { enabled: true, mode: 'sandbox', baseUrl: 'https://sandbox-api.iyzipay.com', label: 'iyzico' },
    paytr: { enabled: true, mode: 'sandbox', merchantId: '', label: 'PayTR' },
    applePay: { enabled: true, merchantId: 'merchant.com.scanandgo.app', merchantName: 'Scan & Go', countryCode: 'TR', currencyCode: 'TRY' },
    googlePay: { enabled: true, environment: 'TEST', merchantId: '01234567890123456789', merchantName: 'Scan & Go', gateway: 'stripe', gatewayMerchantId: '', countryCode: 'TR', currencyCode: 'TRY' },
  };
  try {
    const snap = await db.collection('system').doc('payment_gateways').get();
    if (snap.exists) {
      const data = snap.data() || {};
      return {
        defaultProvider: data.defaultProvider || defaults.defaultProvider,
        stripe: { ...defaults.stripe, ...(data.stripe || {}) },
        iyzico: { ...defaults.iyzico, ...(data.iyzico || {}) },
        paytr: { ...defaults.paytr, ...(data.paytr || {}) },
        applePay: { ...defaults.applePay, ...(data.applePay || {}) },
        googlePay: { ...defaults.googlePay, ...(data.googlePay || {}) },
      };
    }
  } catch (err) {
    console.warn('[payment_gateways] okuma hatası:', err.message);
  }
  return defaults;
}

async function getPaymentSecrets() {
  let docData = {};
  try {
    const snap = await db.collection('system').doc('payment_secrets').get();
    if (snap.exists) docData = snap.data() || {};
  } catch (err) {
    console.warn('[payment_secrets] okuma hatası:', err.message);
  }
  return {
    stripeSecretKey: (process.env.STRIPE_SECRET_KEY || docData.stripeSecretKey || '').trim(),
    stripeWebhookSecret: (process.env.STRIPE_WEBHOOK_SECRET || docData.stripeWebhookSecret || '').trim(),
    iyzicoApiKey: (process.env.IYZICO_API_KEY || docData.iyzicoApiKey || '').trim(),
    iyzicoSecretKey: (process.env.IYZICO_SECRET_KEY || docData.iyzicoSecretKey || '').trim(),
    paytrMerchantKey: (process.env.PAYTR_MERCHANT_KEY || docData.paytrMerchantKey || '').trim(),
    paytrMerchantSalt: (process.env.PAYTR_MERCHANT_SALT || docData.paytrMerchantSalt || '').trim(),
  };
}

/**
 * Admin Web Paneli için yalnızca maskelenmiş gizli anahtar durumunu döner.
 * Ham gizli anahtarlar tarayıcıya ASLA geri gönderilmez.
 */
exports.adminGetPaymentSecretsStatus = functions.https.onCall(async (_data, context) => {
  await verifyAdmin(context);
  const secrets = await getPaymentSecrets();
  return {
    stripe: {
      hasSecretKey: Boolean(secrets.stripeSecretKey),
      maskedSecretKey: maskSecretValue(secrets.stripeSecretKey),
      hasWebhookSecret: Boolean(secrets.stripeWebhookSecret),
      maskedWebhookSecret: maskSecretValue(secrets.stripeWebhookSecret),
    },
    iyzico: {
      hasApiKey: Boolean(secrets.iyzicoApiKey),
      maskedApiKey: maskSecretValue(secrets.iyzicoApiKey),
      hasSecretKey: Boolean(secrets.iyzicoSecretKey),
      maskedSecretKey: maskSecretValue(secrets.iyzicoSecretKey),
    },
    paytr: {
      hasMerchantKey: Boolean(secrets.paytrMerchantKey),
      maskedMerchantKey: maskSecretValue(secrets.paytrMerchantKey),
      hasMerchantSalt: Boolean(secrets.paytrMerchantSalt),
      maskedMerchantSalt: maskSecretValue(secrets.paytrMerchantSalt),
    },
  };
});

/**
 * Admin Web Panelinden girilen gizli PSP anahtarlarını sunucu-yalnız `system/payment_secrets`
 * dokümanına Admin SDK ile yazar. Yalnızca boş olmayan alanlar güncellenir.
 */
exports.adminSavePaymentSecrets = functions.https.onCall(async (data, context) => {
  const adminInfo = await verifyAdmin(context);
  enforceCallableRateLimit(`save_pay_secrets:${adminInfo.uid}`, 15, 60 * 1000);

  const allowedFields = [
    'stripeSecretKey',
    'stripeWebhookSecret',
    'iyzicoApiKey',
    'iyzicoSecretKey',
    'paytrMerchantKey',
    'paytrMerchantSalt',
  ];

  const updates = {};
  const updatedKeyNames = [];
  for (const field of allowedFields) {
    if (typeof data?.[field] === 'string' && data[field].trim().length > 0) {
      updates[field] = data[field].trim();
      updatedKeyNames.push(field);
    }
  }

  if (updatedKeyNames.length === 0) {
    throw new functions.https.HttpsError('invalid-argument', 'Güncellenecek geçerli bir gizli anahtar girilmedi.');
  }

  updates.updatedAt = admin.firestore.FieldValue.serverTimestamp();
  updates.updatedBy = adminInfo.email || adminInfo.uid;

  await db.collection('system').doc('payment_secrets').set(updates, { merge: true });
  await recordAuditLog(adminInfo, 'PAYMENT_SECRETS_UPDATED', 'system/payment_secrets', {
    updatedFields: updatedKeyNames,
  });

  return { success: true, updatedFields: updatedKeyNames };
});

function buildIyzicoV2AuthHeader(apiKey, secretKey, uriPath, requestBody) {
  const randomKey = `${Date.now()}${crypto.randomBytes(6).toString('hex')}`;
  const payload = `${randomKey}${uriPath}${requestBody}`;
  const signature = crypto.createHmac('sha256', secretKey).update(payload).digest('hex');
  const rawToken = `apiKey:${apiKey}&randomKey:${randomKey}&signature:${signature}`;
  return `IYZWSv2 ${Buffer.from(rawToken).toString('base64')}`;
}

function parseAndValidateExpressWalletToken(rawWalletToken) {
  if (rawWalletToken === undefined || rawWalletToken === null) {
    return null;
  }
  let normalizedSerialized = '';
  let tokenId = '';
  if (typeof rawWalletToken === 'string') {
    const trimmed = rawWalletToken.trim();
    if (!trimmed) {
      throw new functions.https.HttpsError('invalid-argument', 'Geçersiz ekspres cüzdan token değeri.');
    }
    normalizedSerialized = trimmed;
    tokenId = trimmed;
  } else if (typeof rawWalletToken === 'object' && !Array.isArray(rawWalletToken)) {
    const keys = Object.keys(rawWalletToken);
    if (keys.length === 0) {
      throw new functions.https.HttpsError('invalid-argument', 'Boş ekspres cüzdan token nesnesi.');
    }
    normalizedSerialized = JSON.stringify(rawWalletToken);
    const candidate = rawWalletToken.paymentMethodId || rawWalletToken.stripeToken || rawWalletToken.id || rawWalletToken.token || '';
    tokenId = typeof candidate === 'string' ? candidate.trim() : '';
  } else {
    throw new functions.https.HttpsError('invalid-argument', 'Geçersiz ekspres cüzdan token biçimi.');
  }

  let tokenType = 'wallet_payload';
  if (tokenId.startsWith('pm_')) tokenType = 'stripe_payment_method';
  else if (tokenId.startsWith('tok_')) tokenType = 'stripe_token';

  const tokenDigest = crypto.createHash('sha256').update(normalizedSerialized).digest('hex').slice(0, 16);
  return {
    hasToken: true,
    tokenId: tokenId || null,
    tokenType,
    tokenDigest,
  };
}

async function initStripePaymentIntent({ amountTry, sessionId, uid, secretKey, expressProvider = null, walletTokenInfo = null }) {
  const params = new URLSearchParams();
  params.append('amount', String(Math.max(100, Math.round(amountTry * 100))));
  params.append('currency', 'try');
  if (walletTokenInfo?.tokenId?.startsWith('pm_')) {
    params.append('payment_method', walletTokenInfo.tokenId);
    params.append('payment_method_types[]', 'card');
  } else if (walletTokenInfo?.tokenId?.startsWith('tok_')) {
    params.append('payment_method_data[type]', 'card');
    params.append('payment_method_data[card][token]', walletTokenInfo.tokenId);
    params.append('payment_method_types[]', 'card');
  } else {
    params.append('automatic_payment_methods[enabled]', 'true');
  }
  params.append('metadata[sessionId]', sessionId);
  params.append('metadata[uid]', uid);
  if (expressProvider) {
    params.append('metadata[expressProvider]', expressProvider);
    params.append('metadata[hasWalletToken]', String(Boolean(walletTokenInfo?.hasToken)));
    if (walletTokenInfo?.tokenDigest) {
      params.append('metadata[walletTokenDigest]', walletTokenInfo.tokenDigest);
    }
  }

  const response = await fetch('https://api.stripe.com/v1/payment_intents', {
    method: 'POST',
    headers: {
      'Authorization': `Bearer ${secretKey}`,
      'Content-Type': 'application/x-www-form-urlencoded',
    },
    body: params.toString(),
  });
  const json = await response.json();
  if (!response.ok || json.error) {
    throw new functions.https.HttpsError(
      'internal',
      `Stripe oturumu başlatılamadı: ${json.error?.message || response.statusText}`
    );
  }
  return {
    paymentIntentId: json.id,
    clientSecret: json.client_secret,
    status: json.status,
    nextActionUrl: json.next_action?.redirect_to_url?.url || null,
  };
}

function isExpectedAmountMatch(expectedTry, receivedTry) {
  if (expectedTry === undefined || expectedTry === null) return true;
  const expected = Number(expectedTry);
  const received = Number(receivedTry);
  if (!Number.isFinite(expected) || !Number.isFinite(received) || expected < 0 || received <= 0) {
    return false;
  }
  return Math.abs(received - expected) <= 0.01;
}

async function verifyStripePaymentIntent(paymentIntentId, secretKey, expectedAmountTry = null) {
  const response = await fetch(`https://api.stripe.com/v1/payment_intents/${encodeURIComponent(paymentIntentId)}`, {
    method: 'GET',
    headers: { 'Authorization': `Bearer ${secretKey}` },
  });
  const json = await response.json();
  if (!response.ok || json.error) {
    throw new functions.https.HttpsError('failed-precondition', `Stripe doğrulama hatası: ${json.error?.message || response.statusText}`);
  }
  const amountReceivedTry = Number(json.amount_received || 0) / 100.0;
  const currencyOk = !json.currency || String(json.currency).toLowerCase() === 'try';
  const amountOk = isExpectedAmountMatch(expectedAmountTry, amountReceivedTry);
  return {
    paid: json.status === 'succeeded' && currencyOk && amountOk,
    status: json.status,
    amountReceivedTry,
    amountMismatch: expectedAmountTry != null && !amountOk,
    gatewayTransactionId: json.id,
  };
}

async function initIyzicoCheckout({ amountTry, sessionId, uid, email, buyerName, items, baseUrl, apiKey, secretKey, callbackUrl }) {
  const uriPath = '/payment/iyzipos/checkoutform/initialize/auth/ecom';
  const amountStr = amountTry.toFixed(2);
  const nameParts = String(buyerName || 'Müşteri').trim().split(/\s+/);
  const firstName = nameParts[0] || 'Müşteri';
  const lastName = nameParts.slice(1).join(' ') || 'ScanGo';

  const basketItems = (items && items.length > 0 ? items : [{ product: { id: 'wallet_topup', name: 'Scan & Go Ödeme', category: 'Retail' }, totalOriginalPrice: amountTry }])
    .map((it, idx) => {
      const p = it.product || {};
      const itemPrice = Math.max(0.01, Number(it.totalOriginalPrice || amountTry) - Number(it.totalSavings || 0));
      return {
        id: String(p.id || `item_${idx}`),
        name: String(p.name || 'Ürün').slice(0, 60),
        category1: String(p.category || 'Grocery').slice(0, 40),
        itemType: 'PHYSICAL',
        price: itemPrice.toFixed(2),
      };
    });

  // iyzico API kuralı: basketItems toplamı == price olmalıdır
  const sumBasket = basketItems.reduce((acc, b) => acc + Number(b.price), 0);
  if (Math.abs(sumBasket - Number(amountStr)) > 0.01 && basketItems.length > 0) {
    basketItems[0].price = Math.max(0.01, Number(basketItems[0].price) + (Number(amountStr) - sumBasket)).toFixed(2);
  }

  const bodyObj = {
    locale: 'tr',
    conversationId: sessionId,
    price: amountStr,
    paidPrice: amountStr,
    currency: 'TRY',
    basketId: sessionId,
    paymentGroup: 'PRODUCT',
    callbackUrl,
    enabledInstallments: [1, 2, 3, 6],
    buyer: {
      id: uid,
      name: firstName,
      surname: lastName,
      gsmNumber: '+905550000000',
      email: email || 'musteri@scanandgo.com',
      identityNumber: '11111111111',
      registrationAddress: 'İstanbul, Türkiye',
      ip: '127.0.0.1',
      city: 'Istanbul',
      country: 'Turkey',
    },
    shippingAddress: {
      contactName: `${firstName} ${lastName}`,
      city: 'Istanbul',
      country: 'Turkey',
      address: 'Scan & Go Mağaza Teslimat',
    },
    billingAddress: {
      contactName: `${firstName} ${lastName}`,
      city: 'Istanbul',
      country: 'Turkey',
      address: 'Scan & Go Mağaza Teslimat',
    },
    basketItems,
  };

  const bodyStr = JSON.stringify(bodyObj);
  const authHeader = buildIyzicoV2AuthHeader(apiKey, secretKey, uriPath, bodyStr);
  const cleanBase = String(baseUrl || 'https://sandbox-api.iyzipay.com').replace(/\/$/, '');

  const response = await fetch(`${cleanBase}${uriPath}`, {
    method: 'POST',
    headers: {
      'Authorization': authHeader,
      'Content-Type': 'application/json',
    },
    body: bodyStr,
  });
  const json = await response.json();
  if (!response.ok || json.status !== 'success') {
    throw new functions.https.HttpsError('internal', `iyzico oturumu başlatılamadı: ${json.errorMessage || response.statusText}`);
  }
  return {
    iyzicoToken: json.token,
    paymentPageUrl: json.paymentPageUrl || null,
    checkoutFormContent: json.checkoutFormContent || null,
  };
}

async function verifyIyzicoCheckout({ token, sessionId, baseUrl, apiKey, secretKey, expectedAmountTry = null }) {
  const uriPath = '/payment/iyzipos/checkoutform/auth/ecom/detail';
  const bodyStr = JSON.stringify({ locale: 'tr', conversationId: sessionId, token });
  const authHeader = buildIyzicoV2AuthHeader(apiKey, secretKey, uriPath, bodyStr);
  const cleanBase = String(baseUrl || 'https://sandbox-api.iyzipay.com').replace(/\/$/, '');

  const response = await fetch(`${cleanBase}${uriPath}`, {
    method: 'POST',
    headers: {
      'Authorization': authHeader,
      'Content-Type': 'application/json',
    },
    body: bodyStr,
  });
  const json = await response.json();
  const rawPaidAmount = json.paidPrice ?? json.price;
  const paidAmountTry = rawPaidAmount !== undefined && rawPaidAmount !== null ? Number(rawPaidAmount) : NaN;
  const currencyOk = !json.currency || String(json.currency).toUpperCase() === 'TRY';
  const conversationOk = !json.conversationId || String(json.conversationId) === String(sessionId);
  const amountOk = isExpectedAmountMatch(expectedAmountTry, paidAmountTry);
  return {
    paid: json.status === 'success' && json.paymentStatus === 'SUCCESS' && currencyOk && conversationOk && amountOk,
    status: json.paymentStatus || json.status,
    paidAmountTry: Number.isFinite(paidAmountTry) ? paidAmountTry : null,
    amountMismatch: expectedAmountTry != null && !amountOk,
    gatewayTransactionId: json.paymentId || token,
  };
}

async function initPaytrToken({ amountTry, sessionId, email, userName, userIp, items, merchantId, merchantKey, merchantSalt, testMode, callbackUrl }) {
  const paymentAmount = String(Math.round(amountTry * 100));
  const merchantOid = sessionId.replace(/[^a-zA-Z0-9]/g, '');
  const basketRows = (items && items.length > 0 ? items : [{ product: { name: 'Scan & Go Ödeme' }, quantity: 1, totalOriginalPrice: amountTry }])
    .map((it) => [String(it.product?.name || 'Ürün').slice(0, 40), (Number(it.totalOriginalPrice || amountTry) / Math.max(1, Number(it.quantity || 1))).toFixed(2), Number(it.quantity || 1)]);
  const userBasket = Buffer.from(JSON.stringify(basketRows)).toString('base64');
  const noInstallment = '0';
  const maxInstallment = '0';
  const currency = 'TL';
  const testModeStr = testMode ? '1' : '0';
  const cleanEmail = email || 'musteri@scanandgo.com';
  const cleanIp = userIp || '127.0.0.1';

  const hashStr = `${merchantId}${cleanIp}${merchantOid}${cleanEmail}${paymentAmount}${userBasket}${noInstallment}${maxInstallment}${currency}${testModeStr}`;
  const paytrToken = crypto.createHmac('sha256', merchantKey).update(hashStr + merchantSalt).digest('base64');

  const form = new URLSearchParams();
  form.append('merchant_id', merchantId);
  form.append('user_ip', cleanIp);
  form.append('merchant_oid', merchantOid);
  form.append('email', cleanEmail);
  form.append('payment_amount', paymentAmount);
  form.append('paytr_token', paytrToken);
  form.append('user_basket', userBasket);
  form.append('debug_on', testModeStr);
  form.append('no_installment', noInstallment);
  form.append('max_installment', maxInstallment);
  form.append('user_name', String(userName || 'ScanGo Müşteri').slice(0, 60));
  form.append('user_address', 'Türkiye');
  form.append('user_phone', '05550000000');
  form.append('merchant_ok_url', `${callbackUrl}&result=ok`);
  form.append('merchant_fail_url', `${callbackUrl}&result=fail`);
  form.append('timeout_limit', '30');
  form.append('currency', currency);
  form.append('test_mode', testModeStr);

  const response = await fetch('https://www.paytr.com/odeme/api/get-token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: form.toString(),
  });
  const json = await response.json();
  if (!response.ok || json.status !== 'success') {
    throw new functions.https.HttpsError('internal', `PayTR oturumu başlatılamadı: ${json.reason || response.statusText}`);
  }
  return {
    paytrToken: json.token,
    merchantOid,
    iframeUrl: `https://www.paytr.com/odeme/guvenli/${json.token}`,
  };
}

/**
 * Sunucu tarafında yetkili sepet hesaplaması (checkoutCart & createPaymentSession ortak mantığı)
 */
async function computeAuthoritativeOrder(uid, data) {
  const items = data.items;
  if (!Array.isArray(items) || items.length === 0) {
    throw new functions.https.HttpsError('invalid-argument', 'Sepetinizde ürün bulunmamaktadır.');
  }

  const storeId = assertSafeDocId(data.storeId, 'storeId');
  const promoCode = (data.promoCode || '').trim().toUpperCase();
  const loyaltyPointsToUse = Math.max(0, parseInt(data.loyaltyPointsToUse || 0, 10));
  const cartStartTime = data.cartStartTime ? new Date(data.cartStartTime) : null;
  const isFreeGiftUnlocked = Boolean(data.isFreeGiftUnlocked);

  const dbReader = {
    getDoc: (ref) => ref.get(),
    getQuery: (q) => q.get(),
  };
  const verifiedItems = [];
  let subtotal = 0.0;
  let totalSavings = 0.0;
  let hasRestrictedItem = false;

  for (const clientItem of items) {
    const resolved = await resolveVerifiedCatalogItem(dbReader, clientItem, storeId);
    if (resolved.hasRestrictedItem) hasRestrictedItem = true;
    subtotal += resolved.totalOriginalPrice;
    totalSavings += resolved.totalSavings;
    verifiedItems.push({
      product: resolved.product,
      quantity: resolved.quantity,
      totalOriginalPrice: resolved.totalOriginalPrice,
      totalSavings: resolved.totalSavings,
    });
  }

  let promoDiscount = 0.0;
  let couponMeta = null;
  if (promoCode) {
    const couponSnap = await db.collection('coupons').doc(promoCode).get();
    if (couponSnap.exists) {
      const coupon = couponSnap.data();
      const isActive = coupon.isActive !== false;
      const minSpend = Number(coupon.minSpend || 0.0);
      const discountPercent = Number(coupon.discountPercent || 0.0);
      const maxUsage = coupon.maxUsage ? Number(coupon.maxUsage) : null;
      const maxUsagePerUser = coupon.maxUsagePerUser ? Number(coupon.maxUsagePerUser) : 1;
      if (isActive && subtotal >= minSpend && discountPercent > 0) {
        const usedCouponId = `${uid}_${promoCode}`;
        const usedCouponSnap = await db.collection('used_coupons').doc(usedCouponId).get();
        const userUsageCount = usedCouponSnap.exists ? Number(usedCouponSnap.data().usageCount || 0) : 0;
        if (userUsageCount >= maxUsagePerUser) {
          throw new functions.https.HttpsError('failed-precondition', `Bu kupon kodu (${promoCode}) daha önce kullanılmıştır.`);
        }
        if (maxUsage !== null && Number(coupon.usageCount || 0) >= maxUsage) {
          throw new functions.https.HttpsError('failed-precondition', `Bu kupon kodunun kullanım limiti dolmuştur.`);
        }
        promoDiscount = (subtotal - totalSavings) * (discountPercent / 100.0);
        totalSavings += promoDiscount;
        couponMeta = { usedCouponId, userUsageCount, maxUsage, promoCode };
      }
    }
  }

  const discountedSubtotal = Math.max(0, subtotal - totalSavings);
  const tax = Math.round(discountedSubtotal * 0.10 * 100) / 100;

  let loyaltyDiscount = 0.0;
  if (loyaltyPointsToUse > 0) {
    const userDoc = await db.collection('users').doc(uid).get();
    const availablePoints = userDoc.exists ? (userDoc.data().loyaltyPoints || 0) : 0;
    if (loyaltyPointsToUse > availablePoints) {
      throw new functions.https.HttpsError('invalid-argument', 'Yetersiz sadakat puanı.');
    }
    loyaltyDiscount = Math.min(discountedSubtotal + tax, loyaltyPointsToUse * 0.10);
  }

  const finalTotal = Math.max(0, Math.round(((discountedSubtotal + tax) - loyaltyDiscount) * 100) / 100);
  const pointsEarned = Math.floor(finalTotal * 0.01);

  if (isFreeGiftUnlocked && subtotal >= 200.0) {
    verifiedItems.push({
      product: {
        id: 'gift_choco',
        barcode: '8690637504600',
        name: 'Free Gift Chocolate',
        turkishName: 'Hediye Çikolata',
        price: 0.0,
        discountPrice: 0.0,
        category: 'Snacks',
        turkishCategory: 'Atıştırmalık',
      },
      quantity: 1,
      totalOriginalPrice: 0.0,
      totalSavings: 0.0,
    });
  }

  let riskPoints = 0;
  const previousReceiptsSnap = await db.collection('receipts').where('userId', '==', uid).limit(5).get();
  if (previousReceiptsSnap.empty) riskPoints += 30;
  if (finalTotal > 500.0) riskPoints += 25;
  if (cartStartTime) {
    const elapsedSeconds = Math.floor((Date.now() - cartStartTime.getTime()) / 1000);
    const totalItemCount = verifiedItems.reduce((acc, it) => acc + it.quantity, 0);
    if (elapsedSeconds > 0 && totalItemCount > 0) {
      const spi = elapsedSeconds / totalItemCount;
      if (spi < 10) riskPoints += 25;
      else if (spi > 300) riskPoints += 20;
    }
  }
  const forceAudit = (Math.floor(Math.random() * 100) < (10 + riskPoints)) || hasRestrictedItem;

  return {
    verifiedItems,
    subtotal: Math.round(subtotal * 100) / 100,
    totalSavings: Math.round(totalSavings * 100) / 100,
    tax,
    loyaltyDiscount: Math.round(loyaltyDiscount * 100) / 100,
    loyaltyPointsToUse,
    pointsEarned,
    finalTotal,
    storeId,
    couponMeta,
    forceAudit,
  };
}

/**
 * HTTPS Callable: createPaymentSession
 * Seçilen PSP (Stripe / iyzico / PayTR / Apple Pay / Google Pay) için sunucuda
 * yetkili tutarla ödeme oturumu başlatır.
 */
exports.createPaymentSession = functions.https.onCall(async (data, context) => {
  const uid = resolveAuthenticatedUid(context, data);
  if (!uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Ödeme başlatmak için oturum açmanız gerekmektedir.');
  }
  enforceCallableRateLimit(`pay_init:${uid}`, 20, 60 * 1000);

  const provider = String(data?.provider || 'stripe').toLowerCase().trim();
  const validProviders = ['stripe', 'iyzico', 'paytr', 'apple_pay', 'google_pay'];
  if (!validProviders.includes(provider)) {
    throw new functions.https.HttpsError('invalid-argument', `Desteklenmeyen ödeme sağlayıcısı: ${provider}`);
  }

  const rawPurpose = String(data?.purpose || 'checkout').trim();
  const validPurposes = ['checkout', 'wallet_topup', 'shared_cart_share'];
  if (!validPurposes.includes(rawPurpose)) {
    throw new functions.https.HttpsError('invalid-argument', `Desteklenmeyen ödeme amacı: ${rawPurpose}`);
  }
  const purpose = rawPurpose;
  const gatewaysConfig = await getPaymentGatewaysPublicConfig();
  const secrets = await getPaymentSecrets();

  // Seçilen sağlayıcının Admin Panel'den aktif olup olmadığını kontrol et
  if (provider === 'stripe' && !gatewaysConfig.stripe.enabled) {
    throw new functions.https.HttpsError('failed-precondition', 'Stripe ödemesi yönetici tarafından devre dışı bırakılmış.');
  }
  if (provider === 'iyzico' && !gatewaysConfig.iyzico.enabled) {
    throw new functions.https.HttpsError('failed-precondition', 'iyzico ödemesi yönetici tarafından devre dışı bırakılmış.');
  }
  if (provider === 'paytr' && !gatewaysConfig.paytr.enabled) {
    throw new functions.https.HttpsError('failed-precondition', 'PayTR ödemesi yönetici tarafından devre dışı bırakılmış.');
  }
  if (provider === 'apple_pay' && !gatewaysConfig.applePay.enabled) {
    throw new functions.https.HttpsError('failed-precondition', 'Apple Pay yönetici tarafından devre dışı bırakılmış.');
  }
  if (provider === 'google_pay' && !gatewaysConfig.googlePay.enabled) {
    throw new functions.https.HttpsError('failed-precondition', 'Google Pay yönetici tarafından devre dışı bırakılmış.');
  }

  let orderSummary = null;
  let finalAmount = 0.0;
  const sharedCartId = assertSafeDocId(data?.sharedCartId, 'sharedCartId');
  if (purpose === 'wallet_topup') {
    finalAmount = Math.round(Number(data?.topUpAmount || 0) * 100) / 100;
    if (isNaN(finalAmount) || finalAmount < 1.0 || finalAmount > 5000.0) {
      throw new functions.https.HttpsError('invalid-argument', 'Cüzdan yükleme tutarı 1.00 TL ile 5,000.00 TL arasında olmalıdır.');
    }
  } else if (purpose === 'shared_cart_share') {
    if (sharedCartId) {
      const cartSnap = await db.collection('shared_carts').doc(sharedCartId).get();
      if (!cartSnap.exists) {
        throw new functions.https.HttpsError('not-found', 'Ortak sepet bulunamadı.');
      }
      const dbReader = {
        getDoc: (ref) => ref.get(),
        getQuery: (q) => q.get(),
      };
      const sharedOrder = await computeAuthoritativeSharedCartOrder(dbReader, cartSnap.data(), uid);
      finalAmount = sharedOrder.shareAmount;
      if (finalAmount <= 0) {
        throw new functions.https.HttpsError('failed-precondition', 'Ödenecek ortak sepet payı bulunmamaktadır.');
      }
      orderSummary = { ...sharedOrder, sharedCartId };
    } else if (data?.topUpAmount !== undefined && data?.topUpAmount !== null) {
      finalAmount = Math.round(Number(data.topUpAmount || 0) * 100) / 100;
      if (isNaN(finalAmount) || finalAmount < 0.5 || finalAmount > 50000.0) {
        throw new functions.https.HttpsError('invalid-argument', 'Geçersiz ortak sepet ödeme tutarı.');
      }
    } else if (Array.isArray(data?.items) && data.items.length > 0) {
      orderSummary = await computeAuthoritativeOrder(uid, data || {});
      finalAmount = orderSummary.finalTotal;
    } else {
      throw new functions.https.HttpsError('invalid-argument', 'Ortak sepet ödemesi için sharedCartId veya sepet bilgisi gereklidir.');
    }
  } else {
    orderSummary = await computeAuthoritativeOrder(uid, data || {});
    finalAmount = orderSummary.finalTotal;
  }

  const sessionId = `PAY-${Date.now()}-${crypto.randomBytes(4).toString('hex').toUpperCase()}`;
  const isExpressWallet = provider === 'apple_pay' || provider === 'google_pay';
  const defaultExpressUnderlying = provider === 'apple_pay'
    ? (gatewaysConfig.applePay?.gateway || gatewaysConfig.defaultProvider || 'stripe')
    : (gatewaysConfig.googlePay?.gateway || gatewaysConfig.defaultProvider || 'stripe');
  const effectiveProvider = isExpressWallet
    ? String(data?.underlyingProvider || defaultExpressUnderlying).toLowerCase().trim()
    : provider;
  if (!['stripe', 'iyzico', 'paytr'].includes(effectiveProvider)) {
    throw new functions.https.HttpsError('invalid-argument', `Geçersiz alt ödeme sağlayıcısı: ${effectiveProvider}`);
  }
  const walletTokenInfo = isExpressWallet
    ? parseAndValidateExpressWalletToken(data?.walletToken)
    : null;

  const projectId = process.env.GCLOUD_PROJECT || 'scan-go-3802d';
  const webhookBaseUrl = `https://us-central1-${projectId}.cloudfunctions.net/paymentWebhook`;
  const userEmail = context.auth?.token?.email || 'musteri@scanandgo.com';
  const userName = context.auth?.token?.name || userEmail.split('@')[0];
  const userIp = context.rawRequest?.ip || '127.0.0.1';

  let gatewayMode = null;
  let clientPayload = {};

  if (effectiveProvider === 'stripe') {
    const isLive = gatewaysConfig.stripe.mode === 'live';
    if (secrets.stripeSecretKey) {
      const pi = await initStripePaymentIntent({
        amountTry: finalAmount,
        sessionId,
        uid,
        secretKey: secrets.stripeSecretKey,
        expressProvider: isExpressWallet ? provider : null,
        walletTokenInfo,
      });
      gatewayMode = isLive ? 'live' : 'sandbox_api';
      clientPayload = {
        paymentIntentId: pi.paymentIntentId,
        clientSecret: pi.clientSecret,
        publishableKey: gatewaysConfig.stripe.publishableKey || '',
        checkoutUrl: pi.nextActionUrl,
      };
    } else if (isLive) {
      throw new functions.https.HttpsError('failed-precondition', 'Stripe canlı modda ancak Secret Key tanımlanmamış.');
    } else if (isSandboxSimulationAllowed()) {
      gatewayMode = 'sandbox_simulation';
    } else {
      throw new functions.https.HttpsError(
        'failed-precondition',
        'Stripe anahtarları yapılandırılmamış ve canlı ortamda sandbox simülasyonuna izin verilmiyor.'
      );
    }
  } else if (effectiveProvider === 'iyzico') {
    const isLive = gatewaysConfig.iyzico.mode === 'live';
    if (secrets.iyzicoApiKey && secrets.iyzicoSecretKey) {
      const iyzRes = await initIyzicoCheckout({
        amountTry: finalAmount,
        sessionId,
        uid,
        email: userEmail,
        buyerName: userName,
        items: orderSummary?.verifiedItems || [],
        baseUrl: isLive ? 'https://api.iyzipay.com' : (gatewaysConfig.iyzico.baseUrl || 'https://sandbox-api.iyzipay.com'),
        apiKey: secrets.iyzicoApiKey,
        secretKey: secrets.iyzicoSecretKey,
        callbackUrl: `${webhookBaseUrl}?provider=iyzico&sessionId=${sessionId}`,
      });
      gatewayMode = isLive ? 'live' : 'sandbox_api';
      clientPayload = {
        iyzicoToken: iyzRes.iyzicoToken,
        checkoutUrl: iyzRes.paymentPageUrl,
        checkoutFormContent: iyzRes.checkoutFormContent,
      };
    } else if (isLive) {
      throw new functions.https.HttpsError('failed-precondition', 'iyzico canlı modda ancak API Key / Secret Key tanımlanmamış.');
    } else if (isSandboxSimulationAllowed()) {
      gatewayMode = 'sandbox_simulation';
    } else {
      throw new functions.https.HttpsError(
        'failed-precondition',
        'iyzico anahtarları yapılandırılmamış ve canlı ortamda sandbox simülasyonuna izin verilmiyor.'
      );
    }
  } else if (effectiveProvider === 'paytr') {
    const isLive = gatewaysConfig.paytr.mode === 'live';
    const merchantId = String(gatewaysConfig.paytr.merchantId || '').trim();
    if (merchantId && secrets.paytrMerchantKey && secrets.paytrMerchantSalt) {
      const paytrRes = await initPaytrToken({
        amountTry: finalAmount,
        sessionId,
        email: userEmail,
        userName,
        userIp,
        items: orderSummary?.verifiedItems || [],
        merchantId,
        merchantKey: secrets.paytrMerchantKey,
        merchantSalt: secrets.paytrMerchantSalt,
        testMode: !isLive,
        callbackUrl: `${webhookBaseUrl}?provider=paytr&sessionId=${sessionId}`,
      });
      gatewayMode = isLive ? 'live' : 'sandbox_api';
      clientPayload = {
        paytrToken: paytrRes.paytrToken,
        merchantOid: paytrRes.merchantOid,
        checkoutUrl: paytrRes.iframeUrl,
      };
    } else if (isLive) {
      throw new functions.https.HttpsError('failed-precondition', 'PayTR canlı modda ancak Merchant ID / Key / Salt tanımlanmamış.');
    } else if (isSandboxSimulationAllowed()) {
      gatewayMode = 'sandbox_simulation';
    } else {
      throw new functions.https.HttpsError(
        'failed-precondition',
        'PayTR anahtarları yapılandırılmamış ve canlı ortamda sandbox simülasyonuna izin verilmiyor.'
      );
    }
  }

  await db.collection('payment_sessions').doc(sessionId).set({
    sessionId,
    uid,
    provider,
    effectiveProvider,
    purpose,
    sharedCartId: sharedCartId || null,
    amount: finalAmount,
    currency: 'TRY',
    status: 'pending',
    consumed: false,
    mode: gatewayMode,
    hasExpressWalletToken: Boolean(walletTokenInfo?.hasToken),
    expressWalletMeta: walletTokenInfo
      ? {
          provider,
          underlyingProvider: effectiveProvider,
          tokenType: walletTokenInfo.tokenType,
          tokenDigest: walletTokenInfo.tokenDigest,
        }
      : null,
    orderSummary: orderSummary || null,
    gatewayMeta: {
      paymentIntentId: clientPayload.paymentIntentId || null,
      iyzicoToken: clientPayload.iyzicoToken || null,
      merchantOid: clientPayload.merchantOid || null,
    },
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  return {
    success: true,
    sessionId,
    provider,
    effectiveProvider,
    purpose,
    amount: finalAmount,
    mode: gatewayMode,
    ...clientPayload,
  };
});

/**
 * HTTPS Callable: verifyAndCompletePayment
 * PSP API veya webhook doğrulaması sonrası ödemeyi onaylar, cüzdan bakiyesi yükler
 * veya atomik transaction ile imzalı SG_GATE_v2 fişini üretir.
 */
exports.verifyAndCompletePayment = functions.https.onCall(async (data, context) => {
  const uid = resolveAuthenticatedUid(context, data);
  if (!uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Ödeme doğrulaması için oturum açmanız gerekmektedir.');
  }
  enforceCallableRateLimit(`pay_verify:${uid}`, 20, 60 * 1000);

  const sessionId = String(data?.sessionId || '').trim();
  if (!sessionId) {
    throw new functions.https.HttpsError('invalid-argument', 'Geçerli bir sessionId gereklidir.');
  }

  const sessionRef = db.collection('payment_sessions').doc(sessionId);
  const sessionSnap = await sessionRef.get();
  if (!sessionSnap.exists) {
    throw new functions.https.HttpsError('not-found', 'Ödeme oturumu bulunamadı.');
  }
  const session = sessionSnap.data();
  if (session.uid !== uid) {
    throw new functions.https.HttpsError('permission-denied', 'Bu ödeme oturumuna erişim yetkiniz yok.');
  }
  if (session.status === 'completed' && session.receiptId) {
    const existingReceipt = await db.collection('receipts').doc(session.receiptId).get();
    if (existingReceipt.exists) {
      return { success: true, alreadyCompleted: true, receipt: { ...existingReceipt.data(), date: new Date().toISOString() } };
    }
  }

  const secrets = await getPaymentSecrets();
  const gatewaysConfig = await getPaymentGatewaysPublicConfig();
  let verifiedPaid = session.status === 'paid';
  let gatewayTransactionId = session.gatewayTransactionId || null;

  if (!verifiedPaid) {
    if (session.mode === 'sandbox_simulation') {
      if (!isSandboxSimulationAllowed()) {
        throw new functions.https.HttpsError(
          'failed-precondition',
          'Canlı ortamda sandbox simülasyon ödemesi onaylanamaz.'
        );
      }
      verifiedPaid = true;
      gatewayTransactionId = `SANDBOX_${session.effectiveProvider.toUpperCase()}_${Date.now()}`;
    } else if (session.effectiveProvider === 'stripe' && session.gatewayMeta?.paymentIntentId) {
      const check = await verifyStripePaymentIntent(
        session.gatewayMeta.paymentIntentId,
        secrets.stripeSecretKey,
        session.amount
      );
      if (check.amountMismatch) {
        throw new functions.https.HttpsError('failed-precondition', 'Stripe ödeme tutarı oturum tutarıyla eşleşmiyor.');
      }
      verifiedPaid = check.paid;
      gatewayTransactionId = check.gatewayTransactionId;
    } else if (session.effectiveProvider === 'iyzico' && session.gatewayMeta?.iyzicoToken) {
      const isLive = gatewaysConfig.iyzico.mode === 'live';
      const check = await verifyIyzicoCheckout({
        token: session.gatewayMeta.iyzicoToken,
        sessionId,
        baseUrl: isLive ? 'https://api.iyzipay.com' : (gatewaysConfig.iyzico.baseUrl || 'https://sandbox-api.iyzipay.com'),
        apiKey: secrets.iyzicoApiKey,
        secretKey: secrets.iyzicoSecretKey,
        expectedAmountTry: session.amount,
      });
      if (check.amountMismatch) {
        throw new functions.https.HttpsError('failed-precondition', 'iyzico ödeme tutarı oturum tutarıyla eşleşmiyor.');
      }
      verifiedPaid = check.paid;
      gatewayTransactionId = check.gatewayTransactionId;
    } else if (session.effectiveProvider === 'paytr') {
      // PayTR sonucu callback webhook üzerinden session.status === 'paid' olarak işaretlenir
      verifiedPaid = session.status === 'paid';
    }
  }

  if (!verifiedPaid) {
    throw new functions.https.HttpsError(
      'failed-precondition',
      'Ödeme sağlayıcısı üzerinden başarılı tahsilat henüz doğrulanamadı. Lütfen ödemeyi tamamlayıp tekrar deneyin.'
    );
  }

  if (session.purpose === 'wallet_topup') {
    let newBalance = 0.0;
    await db.runTransaction(async (transaction) => {
      const freshSession = await transaction.get(sessionRef);
      if (freshSession.data()?.status === 'completed') {
        throw new functions.https.HttpsError('failed-precondition', 'Bu bakiye yükleme oturumu zaten tamamlanmış.');
      }
      const userRef = db.collection('users').doc(uid);
      const userDoc = await transaction.get(userRef);
      if (!userDoc.exists) {
        throw new functions.https.HttpsError('not-found', 'Kullanıcı hesabı bulunamadı.');
      }
      const currentBalance = Number(userDoc.data().balance || 0);
      newBalance = Math.round((currentBalance + Number(session.amount || 0)) * 100) / 100;
      transaction.update(userRef, {
        balance: newBalance,
        lastTopUpAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      transaction.update(sessionRef, {
        status: 'completed',
        gatewayTransactionId,
        completedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    return {
      success: true,
      purpose: 'wallet_topup',
      addedAmount: session.amount,
      newBalance,
      gatewayTransactionId,
    };
  }

  if (session.purpose === 'shared_cart_share') {
    await db.runTransaction(async (transaction) => {
      const freshSession = await transaction.get(sessionRef);
      const freshData = freshSession.data() || {};
      if (freshData.status === 'completed' || freshData.consumed === true) {
        throw new functions.https.HttpsError('failed-precondition', 'Bu ortak sepet ödeme oturumu zaten kullanılmış.');
      }
      transaction.update(sessionRef, {
        status: 'paid',
        consumed: false,
        gatewayTransactionId,
        verifiedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    return {
      success: true,
      purpose: 'shared_cart_share',
      sessionId,
      paidAmount: session.amount,
      gatewayTransactionId,
    };
  }

  const order = session.orderSummary;
  if (!order) {
    throw new functions.https.HttpsError('internal', 'Sipariş özeti bulunamadı.');
  }

  const gateSecret = await getGateSecretKey();
  const receiptId = `SG-${Date.now()}-${Math.floor(Math.random() * 900) + 100}`;
  const auditStatus = order.forceAudit ? 'pending' : 'none';
  const statusPrefix = order.forceAudit ? 'AUDIT_REQUIRED' : 'VERIFIED_EXIT';
  const qrData = generateGateToken(receiptId, statusPrefix, 2, gateSecret);

  const providerLabels = {
    stripe: 'Stripe',
    iyzico: 'iyzico',
    paytr: 'PayTR',
    apple_pay: 'Apple Pay',
    google_pay: 'Google Pay',
  };
  const label = providerLabels[session.provider] || session.provider;
  const paymentMethodLabel = order.loyaltyPointsToUse > 0 ? `${label} + Puan` : label;

  const receiptData = {
    id: receiptId,
    date: admin.firestore.Timestamp.now(),
    items: order.verifiedItems,
    subtotal: order.subtotal,
    savings: order.totalSavings,
    tax: order.tax,
    totalAmount: order.finalTotal,
    paymentMethod: paymentMethodLabel,
    paymentProvider: session.provider,
    paymentSessionId: sessionId,
    gatewayTransactionId,
    qrData,
    userId: uid,
    storeId: order.storeId || null,
    auditStatus,
    loyaltyDiscount: order.loyaltyDiscount || 0,
    loyaltyPointsUsed: order.loyaltyPointsToUse || 0,
    isServerVerified: true,
  };

  await db.runTransaction(async (transaction) => {
    const freshSession = await transaction.get(sessionRef);
    if (freshSession.data()?.status === 'completed') {
      throw new functions.https.HttpsError('failed-precondition', 'Bu ödeme oturumu zaten fişe dönüştürülmüş.');
    }

    const stockUpdates = await prepareAndValidateStockUpdates(transaction, order.verifiedItems, order.storeId);

    const userRef = db.collection('users').doc(uid);
    const userDoc = await transaction.get(userRef);

    for (const update of stockUpdates) {
      transaction.update(update.ref, { stockQuantity: update.nextStock });
    }

    if (userDoc.exists) {
      const currentPoints = Number(userDoc.data().loyaltyPoints || 0);
      const updatedPoints = Math.max(0, currentPoints - (order.loyaltyPointsToUse || 0) + (order.pointsEarned || 0));
      transaction.update(userRef, { loyaltyPoints: updatedPoints });
    }

    transaction.set(db.collection('receipts').doc(receiptId), receiptData);

    if (order.couponMeta) {
      const usedCouponRef = db.collection('used_coupons').doc(order.couponMeta.usedCouponId);
      transaction.set(usedCouponRef, {
        uid,
        promoCode: order.couponMeta.promoCode,
        usageCount: order.couponMeta.userUsageCount + 1,
        lastUsedAt: admin.firestore.FieldValue.serverTimestamp(),
        receiptId,
      }, { merge: true });
      if (order.couponMeta.maxUsage !== null) {
        transaction.update(db.collection('coupons').doc(order.couponMeta.promoCode), {
          usageCount: admin.firestore.FieldValue.increment(1),
        });
      }
    }

    transaction.update(sessionRef, {
      status: 'completed',
      receiptId,
      gatewayTransactionId,
      completedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  });

  return {
    success: true,
    purpose: 'checkout',
    receipt: {
      ...receiptData,
      date: new Date().toISOString(),
    },
  };
});

/**
 * HTTPS Webhook: paymentWebhook
 * Stripe, iyzico ve PayTR tarafından sunucuya gönderilen ödeme sonuç bildirimlerini
 * kriptografik imza doğrulamasıyla işler.
 */
exports.paymentWebhook = functions.https.onRequest(async (req, res) => {
  if (req.method !== 'POST') {
    res.status(405).send('Method Not Allowed');
    return;
  }

  const provider = String(req.query.provider || '').toLowerCase();
  const secrets = await getPaymentSecrets();
  const gatewaysConfig = await getPaymentGatewaysPublicConfig();

  try {
    if (provider === 'stripe') {
      const sigHeader = req.headers['stripe-signature'];
      if (!sigHeader || !secrets.stripeWebhookSecret) {
        res.status(400).send('Missing Stripe signature or webhook secret');
        return;
      }
      const sigParts = { v1: [] };
      for (const part of String(sigHeader).split(',')) {
        const eqIdx = part.indexOf('=');
        if (eqIdx === -1) continue;
        const k = part.slice(0, eqIdx).trim();
        const v = part.slice(eqIdx + 1).trim();
        if (k === 't') sigParts.t = v;
        else if (k === 'v1' && v) sigParts.v1.push(v);
      }
      const timestamp = sigParts.t;
      const tsSeconds = Number(timestamp);
      const nowSeconds = Math.floor(Date.now() / 1000);
      if (!timestamp || !Number.isFinite(tsSeconds) || tsSeconds <= 0 || Math.abs(nowSeconds - tsSeconds) > 300) {
        res.status(400).send('Invalid or expired Stripe webhook timestamp');
        return;
      }

      const rawBody = req.rawBody ? req.rawBody.toString('utf8') : JSON.stringify(req.body || {});
      const expected = crypto.createHmac('sha256', secrets.stripeWebhookSecret).update(`${timestamp}.${rawBody}`).digest('hex');
      const expectedBuf = Buffer.from(expected, 'utf8');
      const signatureValid = sigParts.v1.some((sig) => {
        const sigBuf = Buffer.from(sig, 'utf8');
        return sigBuf.length === expectedBuf.length && crypto.timingSafeEqual(expectedBuf, sigBuf);
      });

      if (!signatureValid) {
        res.status(400).send('Invalid Stripe signature');
        return;
      }

      const event = typeof req.body === 'object' ? req.body : JSON.parse(rawBody);
      if (event.type === 'payment_intent.succeeded') {
        const pi = event.data?.object;
        const sessionId = pi?.metadata?.sessionId;
        if (sessionId) {
          const sessionRef = db.collection('payment_sessions').doc(sessionId);
          const sessionSnap = await sessionRef.get();
          if (!sessionSnap.exists) {
            res.status(404).send('Payment session not found');
            return;
          }
          const sessionData = sessionSnap.data() || {};
          const amountReceivedTry = Number(pi.amount_received ?? pi.amount ?? 0) / 100.0;
          const currencyOk = !pi.currency || String(pi.currency).toLowerCase() === 'try';
          if (!currencyOk || !isExpectedAmountMatch(sessionData.amount, amountReceivedTry)) {
            res.status(400).send('Stripe webhook amount or currency mismatch');
            return;
          }
          if (sessionData.status !== 'completed') {
            await sessionRef.set({
              status: 'paid',
              gatewayTransactionId: pi.id,
              verifiedAmount: amountReceivedTry,
              webhookVerifiedAt: admin.firestore.FieldValue.serverTimestamp(),
            }, { merge: true });
          }
        }
      }
      res.status(200).json({ received: true });
      return;
    }

    if (provider === 'paytr') {
      const body = req.body || {};
      const merchantOid = String(body.merchant_oid || '');
      const status = String(body.status || '');
      const totalAmount = String(body.total_amount || '');
      const incomingHash = String(body.hash || '');

      if (!merchantOid || !incomingHash || !secrets.paytrMerchantKey || !secrets.paytrMerchantSalt) {
        res.status(400).send('FAIL');
        return;
      }

      const expectedHash = crypto
        .createHmac('sha256', secrets.paytrMerchantKey)
        .update(`${merchantOid}${secrets.paytrMerchantSalt}${status}${totalAmount}`)
        .digest('base64');

      if (expectedHash.length !== incomingHash.length || !crypto.timingSafeEqual(Buffer.from(expectedHash), Buffer.from(incomingHash))) {
        res.status(400).send('PAYTR notification failed: bad hash');
        return;
      }

      const sessionQuery = await db.collection('payment_sessions').where('gatewayMeta.merchantOid', '==', merchantOid).limit(1).get();
      if (sessionQuery.empty) {
        res.status(404).send('PAYTR session not found');
        return;
      }

      const sessionDoc = sessionQuery.docs[0];
      const sessionData = sessionDoc.data() || {};
      const receivedTry = Number(totalAmount) / 100.0;
      if (status === 'success' && !isExpectedAmountMatch(sessionData.amount, receivedTry)) {
        res.status(400).send('PAYTR notification failed: amount mismatch');
        return;
      }

      if (sessionData.status !== 'completed') {
        await sessionDoc.ref.set({
          status: status === 'success' ? 'paid' : 'failed',
          gatewayTransactionId: merchantOid,
          verifiedAmount: Number.isFinite(receivedTry) ? receivedTry : null,
          webhookVerifiedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
      }
      res.status(200).send('OK');
      return;
    }

    if (provider === 'iyzico') {
      const token = String(req.body?.token || req.query.token || '').trim();
      const sessionId = String(req.query.sessionId || '').trim();
      if (!token || !sessionId || !secrets.iyzicoApiKey || !secrets.iyzicoSecretKey) {
        res.status(400).send('Invalid iyzico callback');
        return;
      }
      const sessionRef = db.collection('payment_sessions').doc(sessionId);
      const sessionSnap = await sessionRef.get();
      if (!sessionSnap.exists) {
        res.status(404).send('Payment session not found');
        return;
      }
      const sessionData = sessionSnap.data() || {};
      const isLive = gatewaysConfig.iyzico.mode === 'live';
      const check = await verifyIyzicoCheckout({
        token,
        sessionId,
        baseUrl: isLive ? 'https://api.iyzipay.com' : (gatewaysConfig.iyzico.baseUrl || 'https://sandbox-api.iyzipay.com'),
        apiKey: secrets.iyzicoApiKey,
        secretKey: secrets.iyzicoSecretKey,
        expectedAmountTry: sessionData.amount,
      });
      if (check.amountMismatch) {
        if (sessionData.status !== 'completed') {
          await sessionRef.set({
            status: 'failed',
            gatewayTransactionId: check.gatewayTransactionId,
            webhookVerifiedAt: admin.firestore.FieldValue.serverTimestamp(),
          }, { merge: true });
        }
        res.status(400).send('iyzico amount mismatch');
        return;
      }
      if (sessionData.status !== 'completed') {
        await sessionRef.set({
          status: check.paid ? 'paid' : 'failed',
          gatewayTransactionId: check.gatewayTransactionId,
          verifiedAmount: check.paidAmountTry,
          webhookVerifiedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
      }
      res.status(200).send(check.paid ? 'Ödeme doğrulandı, uygulamaya dönebilirsiniz.' : 'Ödeme onaylanmadı.');
      return;
    }

    res.status(400).send('Unknown provider');
  } catch (err) {
    console.error('[paymentWebhook] hata:', err);
    res.status(500).send('Webhook internal error');
  }
});




