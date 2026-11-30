const { AppError } = require('../utils/app_error');

const VISIBILITIES = ['public', 'friends', 'private'];
const MAX_CAPTION = 300;

function cleanCaption(value) {
    if (value === undefined || value === null) return '';
    if (typeof value !== 'string') {
        throw new AppError('Caption không hợp lệ', 400, 'invalid_caption');
    }
    const caption = value.trim();
    if (caption.length > MAX_CAPTION) {
        throw new AppError(`Caption tối đa ${MAX_CAPTION} ký tự`, 400, 'caption_too_long');
    }
    return caption;
}

// Dùng cho POST /api/posts (multipart nên mọi field đều là string)
function validateCreate(body = {}) {
    const visibility = body.visibility ?? 'public';
    if (!VISIBILITIES.includes(visibility)) {
        throw new AppError('Chế độ hiển thị không hợp lệ', 400, 'invalid_visibility');
    }
    return { caption: cleanCaption(body.caption), visibility };
}

// Dùng cho PATCH /api/posts/:id (hiện chỉ cho sửa caption)
function validateUpdate(body = {}) {
    if (body.caption === undefined) {
        throw new AppError('Thiếu caption', 400, 'missing_caption');
    }
    return { caption: cleanCaption(body.caption) };
}

module.exports = { validateCreate, validateUpdate };