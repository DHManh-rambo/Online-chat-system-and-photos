// validators/friend_validator.js
//
// Kiểm tra dữ liệu đầu vào của các API kết bạn.
//
// Vì sao phải kiểm tra kỹ uid?
//   uid được ghép thẳng vào ID document ("fromUid_toUid"). Nếu cho phép ký tự "/"
//   hoặc "_" thì ID bị sai nghĩa (đường dẫn Firestore hỏng, hoặc tách nhầm uid).
//   Uid do Firebase Auth tạo chỉ gồm chữ và số nên quy tắc dưới đây không ảnh hưởng ai.

const { AppError } = require('../utils/app_error');

const UID_PATTERN = /^[A-Za-z0-9-]{1,128}$/;

function failValidation(message) {
    throw new AppError(message, 400, 'validation_error');
}

function isValidUid(value) {
    return typeof value === 'string' && UID_PATTERN.test(value);
}

// POST /api/friends/requests   body: { toUid }
// Trả về toUid đã kiểm tra.
function validateSendRequest(body = {}) {
    if (!isValidUid(body.toUid)) {
        failValidation('Người nhận không hợp lệ');
    }
    return body.toUid;
}

// POST /api/friends/requests/:id/(accept|decline|cancel)
// id có dạng "fromUid_toUid". Tách sẵn ra đây để service không phải tự phân tích chuỗi.
// Trả về { id, fromUid, toUid }.
function validateRequestId(params = {}) {
    const parts = typeof params.id === 'string' ? params.id.split('_') : [];

    const isValid = parts.length === 2 && parts.every(isValidUid) && parts[0] !== parts[1];
    if (!isValid) {
        failValidation('Mã lời mời không hợp lệ');
    }

    const [fromUid, toUid] = parts;
    return { id: params.id, fromUid, toUid };
}

// DELETE /api/friends/:uid
function validateFriendUid(params = {}) {
    if (!isValidUid(params.uid)) {
        failValidation('Người dùng không hợp lệ');
    }
    return params.uid;
}

module.exports = { validateSendRequest, validateRequestId, validateFriendUid, isValidUid };