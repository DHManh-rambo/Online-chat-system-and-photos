// services/search_service.js
//
// Tìm người dùng để kết bạn / nhắn tin.
// Chỉ trả thông tin công khai: uid, fullName, avatarUrl.
//
// Điều kiện một người được xuất hiện trong kết quả:
//   1. Không phải chính mình
//   2. users/{uid}.status === 'active'
//   3. public_profiles/{uid}.allowSearch không phải false (thiếu cờ = cho phép)
//
// Mọi trường hợp "không thấy / bị tắt tìm / chưa active" đều trả mảng rỗng
// giống nhau, để không ai dò được tài khoản nào tồn tại.

const { auth, db } = require('../config/fire_base');
const { AppError } = require('../utils/app_error');
const { normalizeText } = require('../utils/text_normalizer');

const MAX_RESULTS = 10;
// Lấy dư ứng viên vì sau đó còn lọc bỏ người tắt tìm / chưa active
const NAME_CANDIDATE_LIMIT = 30;
// Hai lỗi Auth này nghĩa là "không có người này", không phải lỗi hệ thống
const EMAIL_NOT_FOUND_CODES = ['auth/user-not-found', 'auth/invalid-email'];

function usersCollection() {
    return db.collection('users');
}

function publicProfilesCollection() {
    return db.collection('public_profiles');
}

// ---------- Hàm phụ ----------

// Người đi tìm cũng phải là tài khoản active (giống luồng xin chữ ký upload)
async function assertActiveUser(uid) {
    const doc = await usersCollection().doc(uid).get();
    if (!doc.exists || doc.data().status !== 'active') {
        throw new AppError('Tài khoản chưa được kích hoạt', 403, 'account_not_active');
    }
}

// Thiếu cờ allowSearch được hiểu là cho phép tìm
function isSearchAllowed(profile) {
    return profile.allowSearch !== false;
}

// Chỉ giữ 3 trường công khai, tuyệt đối không trả thêm gì khác
function toSearchResult(uid, profile) {
    return {
        uid,
        fullName: profile.fullName ?? '',
        avatarUrl: profile.avatarUrl ?? null,
    };
}

// Trong danh sách uid, trả về tập các uid có users.status === 'active'.
// Hồ sơ public_profiles của tài khoản bị khóa vẫn còn, nên phải kiểm tra thêm ở đây.
async function findActiveUids(uids) {
    const activeUids = new Set();
    if (uids.length === 0) return activeUids;

    const userDocs = await db.getAll(...uids.map((uid) => usersCollection().doc(uid)));
    userDocs.forEach((doc) => {
        if (doc.exists && doc.data().status === 'active') {
            activeUids.add(doc.id);
        }
    });
    return activeUids;
}

// ---------- Tìm theo email (khớp chính xác) ----------

async function searchByEmail(email, myUid) {
    let authUser;
    try {
        authUser = await auth.getUserByEmail(email);
    } catch (err) {
        if (EMAIL_NOT_FOUND_CODES.includes(err.code)) return [];
        throw err;
    }

    if (authUser.uid === myUid || authUser.disabled) return [];

    const profileDoc = await publicProfilesCollection().doc(authUser.uid).get();
    if (!profileDoc.exists || !isSearchAllowed(profileDoc.data())) return [];

    const activeUids = await findActiveUids([authUser.uid]);
    if (!activeUids.has(authUser.uid)) return [];

    return [toSearchResult(authUser.uid, profileDoc.data())];
}

// ---------- Tìm theo tên (khớp tiền tố) ----------

// `prefix` đã được chuẩn hóa (bỏ dấu, chữ thường) ở validator.
// Firestore không có "chứa chuỗi", nên chỉ tìm được từ đầu tên: "nguy" -> "Nguyễn Văn A".
async function searchByName(prefix, myUid) {
    const snapshot = await publicProfilesCollection()
        .where('searchName', '>=', prefix)
        .where('searchName', '<=', prefix + '\uf8ff')
        .limit(NAME_CANDIDATE_LIMIT)
        .get();

    // Lọc lại bằng fullName thật: searchName do client ghi nên không được tin hoàn toàn
    const candidates = snapshot.docs.filter((doc) => {
        const profile = doc.data();
        return (
            doc.id !== myUid &&
            isSearchAllowed(profile) &&
            normalizeText(profile.fullName).startsWith(prefix)
        );
    });

    const activeUids = await findActiveUids(candidates.map((doc) => doc.id));

    return candidates
        .filter((doc) => activeUids.has(doc.id))
        .slice(0, MAX_RESULTS)
        .map((doc) => toSearchResult(doc.id, doc.data()));
}

// ---------- Hàm chính ----------

// searchQuery: { type: 'email' | 'name', value } lấy từ search_validator
async function searchUsers(searchQuery, myUid) {
    await assertActiveUser(myUid);

    if (searchQuery.type === 'email') {
        return searchByEmail(searchQuery.value, myUid);
    }
    return searchByName(searchQuery.value, myUid);
}

module.exports = { searchUsers };