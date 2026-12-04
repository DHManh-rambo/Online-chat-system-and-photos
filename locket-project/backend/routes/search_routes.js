// routes/search_routes.js
const express = require('express');
const { verifyToken } = require('../middlewares/auth_middleware.js');
const { searchLimiter } = require('../middlewares/rate_limit_middleware.js');
const searchController = require('../controllers/search_controller.js');

const router = express.Router();

// Mọi người dùng đã đăng nhập đều dùng được (không cần admin).
// Thứ tự quan trọng: verifyToken trước để có req.user, rồi mới tới giới hạn tần suất.
router.get('/users', verifyToken, searchLimiter, searchController.searchUsers);

module.exports = router;