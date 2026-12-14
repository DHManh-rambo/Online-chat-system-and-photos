// validators/block_validator.js
const { AppError } = require('../utils/app_error');
const { isValidUid } = require('./friend_validator');

// POST /api/blocks/:uid và DELETE /api/blocks/:uid
// Dùng lại quy tắc uid của friend_validator (uid được ghép vào ID document nên phải chặt).
// Trả về uid của người bị chặn / được bỏ chặn.
function validateTargetUid(params = {}) {
    if (!isValidUid(params.uid)) {
        throw new AppError('Người dùng không hợp lệ', 400, 'validation_error');
    }
    return params.uid;
}

module.exports = { validateTargetUid };