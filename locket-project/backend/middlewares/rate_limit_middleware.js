// middlewares/rate_limit_middleware.js
const rateLimit = require('express-rate-limit');
const { AppError } = require('../utils/app_error');

// Giới hạn tìm kiếm theo từng người dùng đã đăng nhập.
// Middleware này được gắn sau verifyToken nên req.user.uid đã có sẵn.
const searchLimiter = rateLimit({
    windowMs: 60 * 1000, // cửa sổ 1 phút
    limit: 30, // tối đa 30 lượt tìm kiếm mỗi phút
    keyGenerator: (req) => req.user.uid,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    handler: (req, res, next) => {
        next(new AppError('Bạn tìm kiếm quá nhanh, vui lòng thử lại sau', 429, 'too_many_requests'));
    },
});

// Giới hạn tần suất thao tác kết bạn theo từng người dùng (chống bấm liên tục).
// Khác với hạn mức 50 lời mời/ngày (lưu ở Firestore): cái này chỉ chặn tốc độ, nằm trong RAM.
// PHẢI đặt SAU verifyToken vì cần req.user.uid.
const friendLimiter = rateLimit({
    windowMs: 60 * 1000, // cửa sổ 1 phút
    limit: 20, // tối đa 20 thao tác kết bạn mỗi phút
    keyGenerator: (req) => req.user.uid,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    handler: (req, res, next) => {
        next(new AppError('Bạn thao tác quá nhanh, vui lòng thử lại sau', 429, 'too_many_requests'));
    },
});

// Giới hạn thao tác chặn / bỏ chặn theo từng người dùng.
// Tách riêng khỏi friendLimiter để hai chức năng không trừ vào hạn mức của nhau.
// PHẢI đặt SAU verifyToken vì cần req.user.uid.
const blockLimiter = rateLimit({
    windowMs: 60 * 1000, // cửa sổ 1 phút
    limit: 30,
    keyGenerator: (req) => req.user.uid,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    handler: (req, res, next) => {
        next(new AppError('Bạn thao tác quá nhanh, vui lòng thử lại sau', 429, 'too_many_requests'));
    },
});

// Giới hạn riêng cho GET /api/blocks/hidden: đây là thao tác ĐỌC, được gọi mỗi lần mở
// trang cá nhân và tải feed nên cần hạn mức rộng hơn nhiều so với chặn / bỏ chặn.
// PHẢI đặt SAU verifyToken vì cần req.user.uid.
const hiddenLimiter = rateLimit({
    windowMs: 60 * 1000, // cửa sổ 1 phút
    limit: 120,
    keyGenerator: (req) => req.user.uid,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    handler: (req, res, next) => {
        next(new AppError('Bạn thao tác quá nhanh, vui lòng thử lại sau', 429, 'too_many_requests'));
    },
});
// Giới hạn thao tác mở chat (POST /api/chats/direct) theo từng người dùng.
// Tách riêng để không trừ vào hạn mức của kết bạn / chặn.
// Rộng hơn friendLimiter vì mở chat là thao tác nhẹ và hay gặp (mỗi lần bấm "Nhắn tin").
// PHẢI đặt SAU verifyToken vì cần req.user.uid.
// Gửi tin nhắn không đi qua đây: client ghi thẳng Firestore.
const chatLimiter = rateLimit({
    windowMs: 60 * 1000, // cửa sổ 1 phút
    limit: 60, // tối đa 60 thao tác chat mỗi phút
    keyGenerator: (req) => req.user.uid,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    handler: (req, res, next) => {
        next(new AppError('Bạn thao tác quá nhanh, vui lòng thử lại sau', 429, 'too_many_requests'));
    },
});
module.exports = { searchLimiter, friendLimiter, blockLimiter, hiddenLimiter, chatLimiter };