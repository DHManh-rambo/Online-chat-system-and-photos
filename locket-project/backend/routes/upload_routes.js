const express = require('express');
const { verifyToken } = require('../middlewares/auth_middleware.js');
const uploadController = require('../controllers/upload_controller.js');

const router = express.Router();

// Mọi người dùng đã đăng nhập (và active) đều dùng được, không cần admin
router.post('/post-signature', verifyToken, uploadController.signPost);

module.exports = router;