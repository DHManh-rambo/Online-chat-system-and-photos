// Chạy MỘT LẦN để tạo public_profiles cho các user đã có.
//
//   node scripts/migrate_public_profiles.js --dry   (chỉ đếm, không ghi)
//   node scripts/migrate_public_profiles.js         (ghi thật)
//
// Chạy từ thư mục gốc của backend (cùng cấp với config/ và keys/).
// Tài khoản pending bị bỏ qua; có thể chạy lại nhiều lần, kết quả vẫn như nhau.

const { db } = require('../config/fire_base');
const userService = require('../services/user_service');

const CONCURRENCY = 20;

async function main() {
    const dryRun = process.argv.includes('--dry');
    const snapshot = await db.collection('users').get();
    const uids = snapshot.docs.map((doc) => doc.id);

    let written = 0;
    let skipped = 0;

    for (let i = 0; i < uids.length; i += CONCURRENCY) {
        const chunk = uids.slice(i, i + CONCURRENCY);

        const results = await Promise.all(
            chunk.map(async (uid) => {
                if (dryRun) {
                    const status = snapshot.docs.find((d) => d.id === uid).data().status;
                    return status !== undefined && status !== 'pending';
                }
                return userService.syncPublicProfile(uid);
            })
        );

        results.forEach((ok) => (ok ? written++ : skipped++));
    }

    console.log(
        `${dryRun ? '[DRY RUN] ' : ''}Tổng ${uids.length} user: ` +
        `${written} ${dryRun ? 'sẽ được ghi' : 'đã ghi'}, ${skipped} bỏ qua (pending).`
    );
}

main()
    .then(() => process.exit(0))
    .catch((err) => {
        console.error(err);
        process.exit(1);
    });