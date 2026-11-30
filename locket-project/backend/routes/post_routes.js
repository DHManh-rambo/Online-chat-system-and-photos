const express = require('express');
const multer = require('multer');
const { verifyToken } = require('../middlewares/auth_middleware.js');
const postController = require('../controllers/post_controller.js');
const { AppError } = require('../utils/app_error');

const router = express.Router();

// Lưu file trong RAM, không ghi xuống đĩa (giống route avatar)
const upload = multer({
    storage: multer.memoryStorage(),
    limits: { fileSize: 5 * 1024 * 1024 }, // 5MB
    fileFilter: (req, file, cb) => {
        const allowed = ['image/jpeg', 'image/png', 'image/webp'];
        if (!allowed.includes(file.mimetype)) {
            return cb(new AppError('Chỉ chấp nhận ảnh JPG/PNG/WEBP', 400, 'invalid_file_type'));
        }
        cb(null, true);
    },
});

// Bọc multer để chuyển lỗi về AppError
function uploadImage(req, res, next) {
    upload.single('image')(req, res, (err) => {
        if (err) {
            if (err instanceof AppError) return next(err);
            if (err.code === 'LIMIT_FILE_SIZE') {
                return next(new AppError('Ảnh vượt quá 5MB', 400, 'file_too_large'));
            }
            return next(new AppError(err.message || 'Lỗi upload ảnh', 400, 'upload_error'));
        }
        next();
    });
}

// Mọi người dùng đã đăng nhập đều dùng được (không cần admin)
router.use(verifyToken);

router.post('/', uploadImage, postController.create);
router.patch('/:id', postController.updateCaption);
router.delete('/:id', postController.remove);

module.exports = router;