const postService = require('../services/post_service');

// DELETE /api/posts/:id
// Xóa bài (chỉ chủ bài). Đăng bài / sửa caption do app Dart ghi Firestore trực tiếp.
exports.remove = async (req, res) => {
    await postService.deletePost(req.params.id, req.user.uid);
    res.json({ success: true, message: 'Đã xóa bài đăng' });
};