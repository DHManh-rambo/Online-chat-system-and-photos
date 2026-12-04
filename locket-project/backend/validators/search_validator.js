// validators/search_validator.js
const { AppError } = require('../utils/app_error');
const { normalizeText } = require('../utils/text_normalizer');

const MIN_QUERY_LENGTH = 3;
const MAX_QUERY_LENGTH = 50;

// Ném lỗi validation với HTTP 400
function failValidation(message) {
    throw new AppError(message, 400, 'validation_error');
}

// Đọc từ khóa `q` và quyết định kiểu tìm:
//  - có dấu "@"  -> tìm theo email (khớp chính xác)
//  - không có    -> tìm theo tên (khớp tiền tố)
// Trả về { type: 'email' | 'name', value }
function validateSearchQuery(query = {}) {
    // q có thể là mảng nếu client gửi ?q=a&q=b, nên phải kiểm tra kiểu
    const raw = typeof query.q === 'string' ? query.q.trim() : '';

    if (raw.length > MAX_QUERY_LENGTH) {
        failValidation(`Từ khóa tối đa ${MAX_QUERY_LENGTH} ký tự`);
    }

    if (raw.includes('@')) {
        return { type: 'email', value: raw.toLowerCase() };
    }

    const normalizedName = normalizeText(raw);
    if (normalizedName.length < MIN_QUERY_LENGTH) {
        failValidation(`Từ khóa tối thiểu ${MIN_QUERY_LENGTH} ký tự`);
    }
    return { type: 'name', value: normalizedName };
}

module.exports = { validateSearchQuery };