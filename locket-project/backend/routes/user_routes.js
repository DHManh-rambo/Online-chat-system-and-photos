const express = require('express');
const { verifyToken, requireAdmin } = require('../middlewares/auth_middleware.js');
const userController = require('../controllers/user_controller.js');
const multer = require('multer');
const { AppError } = require('../utils/app_error');

const router = express.Router();

// Mọi route trong file này chỉ dành cho admin
router.use(verifyToken, requireAdmin);

router.get('/', userController.list);
router.post('/', userController.create);

router.get('/:uid', userController.getOne);
router.put('/:uid', userController.update);
router.delete('/:uid', userController.remove);

router.patch('/:uid/status', userController.setStatus);
router.post('/:uid/reset-email', userController.sendResetEmail);
router.post('/:uid/password', userController.setPassword);
router.post('/:uid/avatar', uploadAvatar, userController.uploadAvatar);

// Lưu file trong RAM (buffer) — không ghi xuống đĩa
const upload = multer({
    storage: multer.memoryStorage(),
    limits: { fileSize: 5 * 1024 * 1024 }, // 5MB
    fileFilter: (req, file, cb) => {
        const allowed = ['image/jpeg', 'image/png', 'image/webp', 'image/gif'];
        if (!allowed.includes(file.mimetype)) {
            return cb(new AppError('Chỉ chấp nhận ảnh JPG/PNG/WEBP/GIF', 400, 'invalid_file_type'));
        }
        cb(null, true);
    },
});

// Bọc multer để chuyển MulterError → AppError (errorHandler xử lý được)
function uploadAvatar(req, res, next) {
    upload.single('avatar')(req, res, (err) => {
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
module.exports = router;