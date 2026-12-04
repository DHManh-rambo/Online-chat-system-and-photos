// scripts/backfill_search_fields.js
//
// Bổ sung `searchName` và `allowSearch` cho các public_profiles đã có.
// An toàn khi chạy lại nhiều lần (không ghi đè allowSearch đã có).
//
// Chạy thử, không ghi gì:  node scripts/backfill_search_fields.js --dry-run
// Chạy thật:               node scripts/backfill_search_fields.js

const { FieldPath } = require('firebase-admin/firestore');
const { db } = require('../config/fire_base');
const { normalizeText } = require('../utils/text_normalizer');

const BATCH_SIZE = 400; // Firestore cho tối đa 500 thao tác mỗi batch
const isDryRun = process.argv.includes('--dry-run');

async function backfill() {
    const collection = db.collection('public_profiles');

    let lastDoc = null;
    let scanned = 0;
    let updated = 0;

    while (true) {
        let query = collection.orderBy(FieldPath.documentId()).limit(BATCH_SIZE);
        if (lastDoc) query = query.startAfter(lastDoc);

        const snapshot = await query.get();
        if (snapshot.empty) break;

        const batch = db.batch();
        let batchCount = 0;

        snapshot.docs.forEach((doc) => {
            const data = doc.data();
            const searchName = normalizeText(data.fullName);
            const needsSearchName = data.searchName !== searchName;
            const needsAllowSearch = data.allowSearch === undefined;

            if (!needsSearchName && !needsAllowSearch) return;

            const patch = { searchName };
            if (needsAllowSearch) patch.allowSearch = true;

            batch.set(doc.ref, patch, { merge: true });
            batchCount++;
        });

        if (batchCount > 0 && !isDryRun) {
            await batch.commit();
        }

        scanned += snapshot.size;
        updated += batchCount;
        lastDoc = snapshot.docs[snapshot.docs.length - 1];
    }

    console.log(
        `${isDryRun ? '[DRY RUN] ' : ''}Đã quét ${scanned} hồ sơ, cần cập nhật ${updated} hồ sơ.`
    );
}

backfill()
    .then(() => process.exit(0))
    .catch((err) => {
        console.error('Backfill lỗi:', err);
        process.exit(1);
    });