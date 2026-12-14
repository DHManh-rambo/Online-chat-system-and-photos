// routes/block_routes.js
const express = require('express');
const { verifyToken } = require('../middlewares/auth_middleware.js');
const { blockLimiter, hiddenLimiter } = require('../middlewares/rate_limit_middleware.js');
const blockController = require('../controllers/block_controller.js');

const router = express.Router();

// Mọi người dùng đã đăng nhập đều dùng được (không cần admin).
// verifyToken phải chạy trước mọi limiter vì limiter cần req.user.uid.
router.use(verifyToken);

// /hidden phải khai báo trước /:uid để không bị hiểu nhầm "hidden" là một uid.
// Đây là thao tác đọc nên dùng hạn mức riêng, rộng hơn.
router.get('/hidden', hiddenLimiter, blockController.getHiddenUids);

// Chặn / bỏ chặn là thao tác ghi, hạn mức chặt hơn.
router.post('/:uid', blockLimiter, blockController.blockUser);
router.delete('/:uid', blockLimiter, blockController.unblockUser);

module.exports = router;
