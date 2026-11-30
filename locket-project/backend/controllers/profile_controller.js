const profileService = require('../services/profile_service');
const { AppError } = require('../utils/app_error');

const MAX_IDS = 50;
const UID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;

// GET /api/profiles?ids=uid1,uid2,uid3
exports.getMany = async (req, res) => {
    const ids = [
        ...new Set(
            String(req.query.ids || '')
                .split(',')
                .map((id) => id.trim())
                .filter(Boolean)
        ),
    ];

    if (ids.length === 0) {
        throw new AppError('Thiếu danh sách ids', 400, 'missing_ids');
    }
    if (ids.length > MAX_IDS) {
        throw new AppError(`Tối đa ${MAX_IDS} người mỗi lần`, 400, 'too_many_ids');
    }
    if (!ids.every((id) => UID_PATTERN.test(id))) {
        throw new AppError('ids không hợp lệ', 400, 'invalid_ids');
    }

    const profiles = await profileService.getPublicProfiles(ids);
    res.json({ success: true, data: profiles });
};