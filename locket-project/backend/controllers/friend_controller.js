// controllers/friend_controller.js
const friendService = require('../services/friend_service');
const friendValidator = require('../validators/friend_validator');

// POST /api/friends/requests   body: { toUid }
// Gửi lời mời. Trả { status: 'pending' } hoặc { status: 'accepted' } nếu tự động chấp nhận.
exports.sendRequest = async (req, res) => {
    const toUid = friendValidator.validateSendRequest(req.body);
    const data = await friendService.sendRequest(req.user.uid, toUid);
    res.json({ success: true, data });
};

// POST /api/friends/requests/:id/accept
exports.acceptRequest = async (req, res) => {
    const ids = friendValidator.validateRequestId(req.params);
    const data = await friendService.acceptRequest(req.user.uid, ids);
    res.json({ success: true, data });
};

// POST /api/friends/requests/:id/decline
exports.declineRequest = async (req, res) => {
    const ids = friendValidator.validateRequestId(req.params);
    const data = await friendService.declineRequest(req.user.uid, ids);
    res.json({ success: true, data });
};

// POST /api/friends/requests/:id/cancel
exports.cancelRequest = async (req, res) => {
    const ids = friendValidator.validateRequestId(req.params);
    const data = await friendService.cancelRequest(req.user.uid, ids);
    res.json({ success: true, data });
};

// DELETE /api/friends/:uid
exports.unfriend = async (req, res) => {
    const otherUid = friendValidator.validateFriendUid(req.params);
    const data = await friendService.unfriend(req.user.uid, otherUid);
    res.json({ success: true, data });
};