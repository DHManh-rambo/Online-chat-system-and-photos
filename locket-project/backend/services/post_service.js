const { FieldValue } = require('firebase-admin/firestore');
const { db } = require('../config/fire_base');
const cloudinary = require('../config/cloudinary');
const { AppError } = require('../utils/app_error');

function postsCollection() {
    return db.collection('posts');
}

function toIso(value) {
    return value?.toDate ? value.toDate().toISOString() : null;
}

function toDto(doc) {
    const data = doc.data();
    return {
        id: doc.id,
        userId: data.userId,
        imageUrl: data.imageUrl,
        width: data.width,
        height: data.height,
        caption: data.caption,
        visibility: data.visibility,
        createdAt: toIso(data.createdAt),
        updatedAt: toIso(data.updatedAt),
        commentCount: data.commentCount,
        reactionCount: data.reactionCount,
    };
}

// Chỉ tài khoản active mới được đăng bài
async function assertActiveUser(uid) {
    const doc = await db.collection('users').doc(uid).get();
    if (!doc.exists || doc.data().status !== 'active') {
        throw new AppError('Tài khoản chưa được kích hoạt', 403, 'account_not_active');
    }
}

function uploadToCloudinary(uid, file) {
    return new Promise((resolve, reject) => {
        const stream = cloudinary.uploader.upload_stream(
            {
                folder: `locket/posts/${uid}`,
                resource_type: 'image',
                // Giới hạn cạnh dài 1440px, không phóng to ảnh nhỏ
                transformation: [{ width: 1440, height: 1440, crop: 'limit' }],
            },
            (err, response) => (err ? reject(err) : resolve(response))
        );
        stream.end(file.buffer);
    });
}

// Thêm f_auto,q_auto vào URL phân phối: Cloudinary tự chọn định dạng và chất lượng nhẹ nhất
function optimizedUrl(secureUrl) {
    return secureUrl.replace('/upload/', '/upload/f_auto,q_auto/');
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

// ---------- Tạo ----------

async function createPost(uid, file, { caption, visibility }) {
    await assertActiveUser(uid);

    let result;
    try {
        result = await uploadToCloudinary(uid, file);
    } catch (err) {
        console.error('[Cloudinary post upload failed]', {
            message: err.message,
            httpCode: err.http_code,
        });
        throw new AppError(
            `Cloudinary không nhận ảnh: ${err.message || 'upload failed'}`,
            502,
            'cloudinary_upload_failed'
        );
    }

    const ref = postsCollection().doc();
    try {
        await ref.set({
            userId: uid, // luôn lấy từ token, không nhận từ client
            imageUrl: optimizedUrl(result.secure_url),
            imagePublicId: result.public_id,
            width: result.width,
            height: result.height,
            caption,
            visibility,
            viewerIds: [], // sẽ điền khi có bạn bè
            commentCount: 0,
            reactionCount: 0,
            isDeleted: false,
            createdAt: FieldValue.serverTimestamp(),
            updatedAt: FieldValue.serverTimestamp(),
        });
    } catch (err) {
        // Ghi Firestore lỗi thì xóa ảnh vừa upload để không bị mồ côi
        await cloudinary.uploader.destroy(result.public_id).catch(() => { });
        throw err;
    }

    return toDto(await ref.get());
}

// ---------- Sửa caption ----------

async function updateCaption(postId, uid, { caption }) {
    const { ref } = await getOwnedPost(postId, uid);
    await ref.update({ caption, updatedAt: FieldValue.serverTimestamp() });
    return toDto(await ref.get());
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

module.exports = { createPost, updateCaption, deletePost };