// routes/chat_routes.js
const express = require('express');
const { verifyToken } = require('../middlewares/auth_middleware.js');
const { chatLimiter } = require('../middlewares/rate_limit_middleware.js');
const chatController = require('../controllers/chat_controller.js');

const router = express.Router();

// Mọi người dùng đã đăng nhập đều dùng được.
// Thứ tự quan trọng: verifyToken trước để có req.user, rồi mới tới giới hạn tần suất.
router.use(verifyToken, chatLimiter);

router.post('/direct', chatController.openDirectChat);

module.exports = router;