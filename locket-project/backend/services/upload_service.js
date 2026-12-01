const { db } = require('../config/fire_base');
const cloudinary = require('../config/cloudinary');
const { AppError } = require('../utils/app_error');

// Chỉ tài khoản active mới được xin chữ ký đăng bài
async function assertActiveUser(uid) {
    const doc = await db.collection('users').doc(uid).get();
    if (!doc.exists || doc.data().status !== 'active') {
        throw new AppError('Tài khoản chưa được kích hoạt', 403, 'account_not_active');
    }
}

// Ký tham số upload để app Dart tự đẩy ảnh thẳng lên Cloudinary.
// api_secret không bao giờ rời khỏi server. Các tham số dưới đây nằm trong chữ ký
// nên client KHÔNG thể đổi folder, định dạng hay phép biến đổi khi upload.
async function signPostUpload(uid) {
    await assertActiveUser(uid);

    const { cloud_name: cloudName, api_key: apiKey, api_secret: apiSecret } =
        cloudinary.config();
    if (!cloudName || !apiKey || !apiSecret) {
        throw new AppError('Server chưa cấu hình Cloudinary', 500, 'server_error');
    }

    const timestamp = Math.round(Date.now() / 1000);
    const params = {
        folder: `locket/posts/${uid}`,
        allowed_formats: 'jpg,png,webp',
        // Giới hạn cạnh dài 1440px, không phóng to ảnh nhỏ
        transformation: 'c_limit,w_1440,h_1440',
        timestamp,
    };

    const signature = cloudinary.utils.api_sign_request(params, apiSecret);

    // Dart phải gửi ĐÚNG các giá trị trong `params` cùng với api_key và signature
    return { cloudName, apiKey, signature, params };
}

module.exports = { signPostUpload };