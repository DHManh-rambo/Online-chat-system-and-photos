// validators/chat_validator.js
//
// Kiểm tra dữ liệu đầu vào của các API chat.
// Dùng lại isValidUid của friend_validator để quy tắc uid chỉ có MỘT nơi định nghĩa
// (uid không chứa "_" nên ghép/tách chatId "uidA_uidB" luôn đúng).

const { AppError } = require('../utils/app_error');
const { isValidUid } = require('./friend_validator');

// POST /api/chats/direct   body: { otherUid }
// Trả về otherUid đã kiểm tra.
function validateOpenDirect(body = {}) {
    if (!isValidUid(body.otherUid)) {
        throw new AppError('Người dùng không hợp lệ', 400, 'validation_error');
    }
    return body.otherUid;
}

module.exports = { validateOpenDirect };