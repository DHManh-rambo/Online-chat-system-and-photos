// controllers/chat_controller.js
const chatService = require('../services/chat_service');
const chatValidator = require('../validators/chat_validator');

// POST /api/chats/direct   body: { otherUid }
// Tạo hoặc lấy chat direct. Trả { chatId, created }.
exports.openDirectChat = async (req, res) => {
    const otherUid = chatValidator.validateOpenDirect(req.body);
    const data = await chatService.openDirectChat(req.user.uid, otherUid);
    res.json({ success: true, data });
};