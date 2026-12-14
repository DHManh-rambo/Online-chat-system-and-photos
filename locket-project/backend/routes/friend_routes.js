// routes/friend_routes.js
const express = require('express');
const { verifyToken } = require('../middlewares/auth_middleware.js');
const { friendLimiter } = require('../middlewares/rate_limit_middleware.js');
const friendController = require('../controllers/friend_controller.js');

const router = express.Router();

// Mọi người dùng đã đăng nhập đều dùng được (không cần admin).
// Thứ tự quan trọng: verifyToken trước để có req.user, rồi mới tới giới hạn tần suất.
router.use(verifyToken, friendLimiter);

router.post('/requests', friendController.sendRequest);
router.post('/requests/:id/accept', friendController.acceptRequest);
router.post('/requests/:id/decline', friendController.declineRequest);
router.post('/requests/:id/cancel', friendController.cancelRequest);
router.delete('/:uid', friendController.unfriend);

module.exports = router;