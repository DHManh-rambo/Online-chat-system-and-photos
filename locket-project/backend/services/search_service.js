// services/search_service.js
//
// Tìm người dùng để kết bạn / nhắn tin.
// Chỉ trả thông tin công khai: uid, fullName, avatarUrl.
//
// Điều kiện một người được xuất hiện trong kết quả:
//   1. Không phải chính mình
//   2. users/{uid}.status === 'active'
//   3. Không phải admin (users.role === 'admin' HOẶC custom claim admin === true)
//   4. Tài khoản Firebase Auth chưa bị vô hiệu hóa
//   5. public_profiles/{uid}.allowSearch không phải false (thiếu cờ = cho phép)
//   6. Không có chặn ở bất kỳ chiều nào giữa người tìm và người được tìm
//      (hiddenUids do block_service tính, truyền vào từ controller)
//
// Mọi trường hợp "không thấy / bị tắt tìm / chưa active / là admin" đều trả
// mảng rỗng giống nhau, để không ai dò được tài khoản nào tồn tại.

const { auth, db } = require('../config/fire_base');
const { AppError } = require('../utils/app_error');
const { normalizeText } = require('../utils/text_normalizer');

const MAX_RESULTS = 10;
// Lấy dư ứng viên vì sau đó còn lọc bỏ người tắt tìm / admin / chưa active.
// Phải <= 100 vì auth.getUsers chỉ nhận tối đa 100 uid mỗi lần.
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

// users.role có thể bị viết hoa/thường lẫn lộn ở dữ liệu cũ nên so sánh không phân biệt hoa thường
function isAdminRole(role) {
    return String(role ?? '').toLowerCase() === 'admin';
}

// Trong danh sách uid, trả về tập uid ĐƯỢC PHÉP xuất hiện trong kết quả tìm kiếm.
// Kiểm tra cả Firestore (users) lẫn Firebase Auth vì hồ sơ public_profiles
// của tài khoản bị khóa hoặc của admin vẫn còn tồn tại.
async function findSearchableUids(uids) {
    const searchable = new Set();
    if (uids.length === 0) return searchable;

    const [userDocs, authResult] = await Promise.all([
        db.getAll(...uids.map((uid) => usersCollection().doc(uid))),
        auth.getUsers(uids.map((uid) => ({ uid }))),
    ]);

    const authByUid = new Map(authResult.users.map((authUser) => [authUser.uid, authUser]));

    userDocs.forEach((doc) => {
        if (!doc.exists) return;

        const data = doc.data();
        const authUser = authByUid.get(doc.id);

        if (!authUser || authUser.disabled) return; // không có trên Auth hoặc đã bị khóa
        if (data.status !== 'active') return; // pending / locked
        if (isAdminRole(data.role)) return; // admin theo Firestore
        if (authUser.customClaims?.admin === true) return; // admin theo custom claim

        searchable.add(doc.id);
    });
    return searchable;
}

// ---------- Tìm theo email (khớp chính xác) ----------

async function searchByEmail(email, myUid, hiddenUids) {
    let authUser;
    try {
        authUser = await auth.getUserByEmail(email);
    } catch (err) {
        if (EMAIL_NOT_FOUND_CODES.includes(err.code)) return [];
        throw err;
    }

    if (authUser.uid === myUid) return [];
    if (hiddenUids.has(authUser.uid)) return []; // có chặn ở một trong hai chiều

    const profileDoc = await publicProfilesCollection().doc(authUser.uid).get();
    if (!profileDoc.exists || !isSearchAllowed(profileDoc.data())) return [];

    const searchableUids = await findSearchableUids([authUser.uid]);
    if (!searchableUids.has(authUser.uid)) return [];

    return [toSearchResult(authUser.uid, profileDoc.data())];
}

// ---------- Tìm theo tên (khớp tiền tố) ----------

// `prefix` đã được chuẩn hóa (bỏ dấu, chữ thường) ở validator.
// Firestore không có "chứa chuỗi", nên chỉ tìm được từ đầu tên: "nguy" -> "Nguyễn Văn A".
async function searchByName(prefix, myUid, hiddenUids) {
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
            !hiddenUids.has(doc.id) && // có chặn ở một trong hai chiều
            isSearchAllowed(profile) &&
            normalizeText(profile.fullName).startsWith(prefix)
        );
    });

    const searchableUids = await findSearchableUids(candidates.map((doc) => doc.id));

    return candidates
        .filter((doc) => searchableUids.has(doc.id))
        .slice(0, MAX_RESULTS)
        .map((doc) => toSearchResult(doc.id, doc.data()));
}

// ---------- Hàm chính ----------

// searchQuery: { type: 'email' | 'name', value } lấy từ search_validator
async function searchUsers(searchQuery, myUid, hiddenUids) {
    await assertActiveUser(myUid);

    if (searchQuery.type === 'email') {
        return searchByEmail(searchQuery.value, myUid, hiddenUids);
    }
    return searchByName(searchQuery.value, myUid, hiddenUids);
}

module.exports = { searchUsers, assertActiveUser, findSearchableUids };
