const postService = require('../services/post_service');
const postValidator = require('../validators/post_validator');
const { AppError } = require('../utils/app_error');

// POST /api/posts
// Đăng ảnh (multipart/form-data: image, caption, visibility)
exports.create = async (req, res) => {
    if (!req.file) {
        throw new AppError('Vui lòng chọn ảnh để đăng', 400, 'missing_file');
    }
    const data = postValidator.validateCreate(req.body);
    const post = await postService.createPost(req.user.uid, req.file, data);
    res.status(201).json({ success: true, data: post });
};

// PATCH /api/posts/:id
// Sửa caption (chỉ chủ bài)
exports.updateCaption = async (req, res) => {
    const post = await postService.updateCaption(
        req.params.id,
        req.user.uid,
        postValidator.validateUpdate(req.body)
    );
    res.json({ success: true, data: post });
};

// DELETE /api/posts/:id
// Xóa bài (chỉ chủ bài)
exports.remove = async (req, res) => {
    await postService.deletePost(req.params.id, req.user.uid);
    res.json({ success: true, message: 'Đã xóa bài đăng' });
};