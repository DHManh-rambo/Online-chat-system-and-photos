const { FieldValue } = require('firebase-admin/firestore');
const { db } = require('../config/fire_base');
const cloudinary = require('../config/cloudinary');
const { AppError } = require('../utils/app_error');

function postsCollection() {
    return db.collection('posts');
}

// Lấy bài và kiểm tra: tồn tại, chưa xóa, đúng chủ bài
async function getOwnedPost(postId, uid) {
    const ref = postsCollection().doc(postId);
    const doc = await ref.get();

    if (!doc.exists || doc.data().isDeleted === true) {
        throw new AppError('Không tìm thấy bài đăng', 404, 'post_not_found');
    }
    if (doc.data().userId !== uid) {
        throw new AppError('Bạn không có quyền với bài đăng này', 403, 'forbidden');
    }
    return { ref, data: doc.data() };
}

// ---------- Xóa (mềm) ----------

async function deletePost(postId, uid) {
    const { ref, data } = await getOwnedPost(postId, uid);

    await ref.update({
        isDeleted: true,
        updatedAt: FieldValue.serverTimestamp(),
    });

    // Xóa ảnh thật trên Cloudinary. Lỗi ở đây chỉ log, bài đã ẩn rồi.
    if (data.imagePublicId) {
        try {
            await cloudinary.uploader.destroy(data.imagePublicId, { invalidate: true });
        } catch (err) {
            console.error('[Cloudinary destroy failed]', data.imagePublicId, err.message);
        }
    }
}

module.exports = { deletePost };