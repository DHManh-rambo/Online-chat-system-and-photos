// controllers/search_controller.js
const searchService = require('../services/search_service');
const blockService = require('../services/block_service');
const searchValidator = require('../validators/search_validator');

// GET /api/search/users?q=...
// Tìm người dùng theo tên (tiền tố) hoặc email (chính xác).
// Chỉ trả uid, fullName, avatarUrl. Không trả người có chặn với mình (cả hai chiều).
exports.searchUsers = async (req, res) => {
    const searchQuery = searchValidator.validateSearchQuery(req.query);
    const hiddenUids = await blockService.getHiddenUids(req.user.uid);
    const users = await searchService.searchUsers(searchQuery, req.user.uid, hiddenUids);
    res.json({ success: true, data: { users } });
};