const express = require('express');
const { verifyToken } = require('../middlewares/auth_middleware.js');
const postController = require('../controllers/post_controller.js');

const router = express.Router();

// Đăng bài và sửa caption đã chuyển sang app Dart (ghi Firestore trực tiếp).
// Backend chỉ giữ việc xóa vì cần api_secret để xóa ảnh trên Cloudinary.
router.delete('/:id', verifyToken, postController.remove);

module.exports = router;