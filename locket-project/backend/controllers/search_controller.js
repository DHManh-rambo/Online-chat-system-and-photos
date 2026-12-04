// controllers/search_controller.js
const searchService = require('../services/search_service');
const searchValidator = require('../validators/search_validator');

// GET /api/search/users?q=...
// Tìm người dùng theo tên (tiền tố) hoặc email (chính xác).
// Chỉ trả uid, fullName, avatarUrl.
exports.searchUsers = async (req, res) => {
    const searchQuery = searchValidator.validateSearchQuery(req.query);
    const users = await searchService.searchUsers(searchQuery, req.user.uid);
    res.json({ success: true, data: { users } });
};