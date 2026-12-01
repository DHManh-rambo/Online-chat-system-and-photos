const uploadService = require('../services/upload_service');

// POST /api/uploads/post-signature
// Trả về chữ ký để app upload ảnh bài đăng thẳng lên Cloudinary
exports.signPost = async (req, res) => {
    const data = await uploadService.signPostUpload(req.user.uid);
    res.json({ success: true, data });
};