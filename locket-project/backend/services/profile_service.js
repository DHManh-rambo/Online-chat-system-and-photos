const { db } = require('../config/fire_base');

// Chỉ trả thông tin công khai: KHÔNG có email, SĐT, ngày sinh
async function getPublicProfiles(ids) {
    const refs = ids.map((id) => db.collection('users').doc(id));
    const docs = await db.getAll(...refs);

    return docs
        .filter((doc) => doc.exists)
        .map((doc) => {
            const data = doc.data();
            return {
                uid: doc.id,
                fullName: data.fullName ?? data.displayName ?? '',
                avatarUrl: data.avatarUrl ?? data.photoURL ?? null,
            };
        });
}

module.exports = { getPublicProfiles };