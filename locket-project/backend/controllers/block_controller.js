// controllers/block_controller.js
const blockService = require('../services/block_service');
const blockValidator = require('../validators/block_validator');

// POST /api/blocks/:uid
// Chặn một người dùng. Trả { blocked: true }.
exports.blockUser = async (req, res) => {
    const targetUid = blockValidator.validateTargetUid(req.params);
    const data = await blockService.blockUser(req.user.uid, targetUid);
    res.json({ success: true, data });
};

// DELETE /api/blocks/:uid
// Bỏ chặn. Không tự khôi phục bạn bè. Trả { blocked: false }.
exports.unblockUser = async (req, res) => {
    const targetUid = blockValidator.validateTargetUid(req.params);
    const data = await blockService.unblockUser(req.user.uid, targetUid);
    res.json({ success: true, data });
};

// GET /api/blocks/hidden
// Danh sách uid cần giấu khỏi người đang đăng nhập (feed, trang cá nhân...).
// Gộp cả hai chiều chặn, KHÔNG có nhãn, để người bị chặn không biết mình bị chặn.
exports.getHiddenUids = async (req, res) => {
    const hiddenUids = await blockService.getHiddenUids(req.user.uid);
    res.json({ success: true, data: { hiddenUids: [...hiddenUids] } });
};