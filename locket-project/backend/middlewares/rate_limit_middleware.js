// middlewares/rate_limit_middleware.js
const rateLimit = require('express-rate-limit');
const { AppError } = require('../utils/app_error');

// Giới hạn số lần tìm kiếm theo từng người dùng (không theo IP).
// PHẢI đặt SAU verifyToken vì cần req.user.uid.
// Lưu ý: bộ đếm nằm trong RAM. Nếu chạy nhiều instance server thì cần store dùng chung (vd Redis).
const searchLimiter = rateLimit({
    windowMs: 60 * 1000, // cửa sổ 1 phút
    limit: 30, // tối đa 30 lượt tìm mỗi phút (đã tính ô tìm kiếm có debounce)
    keyGenerator: (req) => req.user.uid,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    handler: (req, res, next) => {
        next(new AppError('Bạn tìm kiếm quá nhanh, vui lòng thử lại sau', 429, 'too_many_requests'));
    },
});

module.exports = { searchLimiter };