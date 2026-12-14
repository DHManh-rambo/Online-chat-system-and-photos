// services/friend_service.js
//
// Nghiệp vụ kết bạn. Đây là NƠI DUY NHẤT được ghi vào friend_requests và friendships
// (Security Rules đặt write: false cho hai collection này).
//
// Dữ liệu:
//   friend_requests/{fromUid_toUid}  { fromUid, toUid, status, createdAt, respondedAt }
//   friendships/{uidA_uidB}          { memberIds[2], createdAt }   (hai uid sắp xếp alphabet)
//   friend_request_quota/{uid_ngày}  { uid, count, expireAt }      (đếm lời mời mỗi ngày)
//   blocks/{blockerUid_blockedUid}   do block_service ghi. Ở đây chỉ ĐỌC để chặn gửi/chấp nhận lời mời.//
// Trạng thái lời mời:
//   pending -> accepted (người nhận chấp nhận)
//           -> declined (người nhận từ chối, KHÔNG báo người gửi)
//           -> cancelled (người gửi hủy)
//
// Quy ước: kiểm tra gọi Auth / tra người dùng làm TRƯỚC transaction, vì transaction
// có thể bị Firestore chạy lại nhiều lần, không nên gọi dịch vụ ngoài bên trong.

const { FieldValue } = require('firebase-admin/firestore');
const { db } = require('../config/fire_base');
const { AppError } = require('../utils/app_error');
const { assertActiveUser, findSearchableUids } = require('./search_service');

const DAILY_REQUEST_LIMIT = 50;
const BATCH_LIMIT = 500; // Firestore: tối đa 500 thao tác mỗi batch

const STATUS = {
    PENDING: 'pending',
    ACCEPTED: 'accepted',
    DECLINED: 'declined',
    CANCELLED: 'cancelled',
};

// Dùng chung cho mọi lý do "không gửi được" (không tồn tại, bị khóa, là admin, bị chặn...)
// để người gửi không dò được tài khoản nào tồn tại hay ai đã chặn mình.
const UNAVAILABLE_MESSAGE = 'Không thể gửi lời mời kết bạn cho người dùng này';

const vnDateFormatter = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Ho_Chi_Minh' });

// ---------- Truy cập collection và tạo ID ----------

function requestsCollection() {
    return db.collection('friend_requests');
}

function friendshipsCollection() {
    return db.collection('friendships');
}

function blocksCollection() {
    return db.collection('blocks');
}

function quotaCollection() {
    return db.collection('friend_request_quota');
}

// ID friendships: hai uid sắp xếp alphabet rồi nối, nên A-B và B-A cho cùng một ID
function friendshipId(uidA, uidB) {
    return [uidA, uidB].sort().join('_');
}

// ID lời mời có hướng: fromUid_toUid
function requestId(fromUid, toUid) {
    return `${fromUid}_${toUid}`;
}

// Hạn mức tính theo ngày giờ Việt Nam, ví dụ "2026-12-05"
function todayKey() {
    return vnDateFormatter.format(new Date());
}

// ---------- Hàm phụ ----------

function unavailableError() {
    return new AppError(UNAVAILABLE_MESSAGE, 400, 'friend_unavailable');
}

function requestNotFoundError() {
    return new AppError('Lời mời không tồn tại', 404, 'request_not_found');
}

// Người nhận phải "tìm thấy được" theo đúng bộ điều kiện của chức năng tìm kiếm:
// active, không phải admin, Firebase Auth chưa bị khóa.
// (allowSearch KHÔNG áp dụng ở đây: tắt "cho tìm thấy" không có nghĩa là chặn lời mời.)
async function assertUserAvailable(uid) {
    const availableUids = await findSearchableUids([uid]);
    if (!availableUids.has(uid)) throw unavailableError();
}

// Chấp nhận lời mời, dùng chung cho hai trường hợp:
//   - người nhận bấm Chấp nhận
//   - gửi lời mời cho người đã gửi mình trước đó (tự động chấp nhận)
// Chỉ GHI vào transaction, phải gọi sau khi đã đọc xong mọi thứ cần đọc.
function acceptInTransaction(tx, { requestRef, senderUid, receiverUid }) {
    tx.update(requestRef, {
        status: STATUS.ACCEPTED,
        respondedAt: FieldValue.serverTimestamp(),
    });
    tx.set(friendshipsCollection().doc(friendshipId(senderUid, receiverUid)), {
        memberIds: [senderUid, receiverUid].sort(),
        createdAt: FieldValue.serverTimestamp(),
    });

    // TODO(Giai đoạn 7 - Thông báo): tạo thông báo "đã chấp nhận" cho senderUid
    // ngay tại đây, trong cùng transaction để ba việc cùng thành công hoặc cùng thất bại.
}

// ---------- 4. Gửi lời mời ----------

async function sendRequest(fromUid, toUid) {
    if (fromUid === toUid) {
        throw new AppError('Không thể kết bạn với chính mình', 400, 'self_request');
    }

    await assertActiveUser(fromUid);
    await assertUserAvailable(toUid);

    const sentRef = requestsCollection().doc(requestId(fromUid, toUid));
    const receivedRef = requestsCollection().doc(requestId(toUid, fromUid));
    const quotaRef = quotaCollection().doc(`${fromUid}_${todayKey()}`);

    return db.runTransaction(async (tx) => {
        // Đọc hết một lượt rồi mới ghi (yêu cầu của Firestore transaction)
        const [friendship, blockedByMe, blockedMe, sent, received, quota] = await tx.getAll(
            friendshipsCollection().doc(friendshipId(fromUid, toUid)),
            blocksCollection().doc(requestId(fromUid, toUid)),
            blocksCollection().doc(requestId(toUid, fromUid)),
            sentRef,
            receivedRef,
            quotaRef
        );

        // Chặn ở bất kỳ chiều nào: trả thông báo chung, không nói ai chặn ai
        if (blockedByMe.exists || blockedMe.exists) throw unavailableError();

        if (friendship.exists) {
            throw new AppError('Hai bạn đã là bạn bè', 409, 'already_friends');
        }
        if (sent.exists && sent.data().status === STATUS.PENDING) {
            throw new AppError('Bạn đã gửi lời mời cho người này rồi', 409, 'request_already_sent');
        }

        // Người kia đã gửi cho mình trước: tự động chấp nhận, không tạo lời mời thứ hai.
        // Trường hợp này không tính vào hạn mức mỗi ngày.
        if (received.exists && received.data().status === STATUS.PENDING) {
            acceptInTransaction(tx, { requestRef: receivedRef, senderUid: toUid, receiverUid: fromUid });
            return { status: STATUS.ACCEPTED };
        }

        const sentToday = quota.exists ? quota.data().count : 0;
        if (sentToday >= DAILY_REQUEST_LIMIT) {
            throw new AppError(
                'Hôm nay bạn đã gửi quá nhiều lời mời, vui lòng thử lại vào ngày mai',
                429,
                'daily_limit_reached'
            );
        }

        // Dùng set (không phải create) để ghi đè lời mời cũ đã declined/cancelled/accepted:
        // ID cố định theo cặp người nên vẫn chỉ có một doc cho mỗi hướng.
        tx.set(sentRef, {
            fromUid,
            toUid,
            status: STATUS.PENDING,
            createdAt: FieldValue.serverTimestamp(),
            respondedAt: null,
        });
        tx.set(quotaRef, {
            uid: fromUid,
            count: sentToday + 1,
            // Có thể bật TTL policy của Firestore trên trường này để tự dọn doc cũ
            expireAt: new Date(Date.now() + 3 * 24 * 60 * 60 * 1000),
        });

        return { status: STATUS.PENDING };
    });
}

// ---------- 5. Chấp nhận lời mời ----------

// ids: { id, fromUid, toUid } từ friend_validator.validateRequestId
async function acceptRequest(uid, ids) {
    // Chỉ người nhận mới được chấp nhận. Trả "không tồn tại" để không lộ lời mời của người khác.
    if (ids.toUid !== uid) throw requestNotFoundError();

    await assertActiveUser(uid);
    // Người gửi có thể đã bị khóa hoặc đổi thành admin kể từ lúc gửi
    await assertUserAvailable(ids.fromUid);

    const requestRef = requestsCollection().doc(ids.id);

    return db.runTransaction(async (tx) => {
        const [request, blockedBySender, blockedByReceiver] = await tx.getAll(
            requestRef,
            blocksCollection().doc(requestId(ids.fromUid, ids.toUid)),
            blocksCollection().doc(requestId(ids.toUid, ids.fromUid))
        );

        if (!request.exists) throw requestNotFoundError();

        // Gọi lại khi đã chấp nhận rồi thì coi như thành công (an toàn khi client gửi lặp)
        if (request.data().status === STATUS.ACCEPTED) return { status: STATUS.ACCEPTED };

        if (request.data().status !== STATUS.PENDING) {
            throw new AppError('Lời mời không còn hiệu lực', 409, 'request_not_pending');
        }
        if (blockedBySender.exists || blockedByReceiver.exists) {
            throw new AppError('Lời mời không còn hiệu lực', 409, 'request_not_pending');
        }

        acceptInTransaction(tx, { requestRef, senderUid: ids.fromUid, receiverUid: ids.toUid });
        return { status: STATUS.ACCEPTED };
    });
}

// ---------- 6 và 7. Từ chối / Hủy lời mời ----------

// Chuyển một lời mời từ pending sang trạng thái kết thúc (declined hoặc cancelled).
// Gọi lại khi đã ở đúng trạng thái đó thì trả về thành công.
async function closePendingRequest(requestId, newStatus) {
    const requestRef = requestsCollection().doc(requestId);

    return db.runTransaction(async (tx) => {
        const request = await tx.get(requestRef);
        if (!request.exists) throw requestNotFoundError();

        const currentStatus = request.data().status;
        if (currentStatus === newStatus) return { status: newStatus };

        if (currentStatus !== STATUS.PENDING) {
            throw new AppError('Lời mời đã được xử lý', 409, 'request_not_pending');
        }

        tx.update(requestRef, {
            status: newStatus,
            respondedAt: FieldValue.serverTimestamp(),
        });
        return { status: newStatus };
    });
}

// Từ chối: chỉ người nhận. Không báo cho người gửi (không tạo thông báo nào).
async function declineRequest(uid, ids) {
    if (ids.toUid !== uid) throw requestNotFoundError();
    return closePendingRequest(ids.id, STATUS.DECLINED);
}

// Hủy lời mời đã gửi: chỉ người gửi, và chỉ khi còn pending.
async function cancelRequest(uid, ids) {
    if (ids.fromUid !== uid) throw requestNotFoundError();

    // TODO(Giai đoạn 7 - Thông báo): xóa thông báo chưa đọc của người nhận về lời mời này.
    return closePendingRequest(ids.id, STATUS.CANCELLED);
}

// ---------- 9. Hủy kết bạn ----------

// Chỉ xóa friendships. KHÔNG đụng tới chats: chat direct đã có vẫn nhắn được bình thường.
// Mất quyền đọc bài viết chế độ "Bạn bè" sẽ do bước bài viết kiểm tra qua friendships.
async function unfriend(uid, otherUid) {
    if (uid === otherUid) {
        throw new AppError('Dữ liệu không hợp lệ', 400, 'validation_error');
    }

    const friendshipRef = friendshipsCollection().doc(friendshipId(uid, otherUid));

    return db.runTransaction(async (tx) => {
        const [friendship, sent, received] = await tx.getAll(
            friendshipRef,
            requestsCollection().doc(requestId(uid, otherUid)),
            requestsCollection().doc(requestId(otherUid, uid))
        );

        if (friendship.exists) tx.delete(friendshipRef);

        // Đóng nốt lời mời còn dang dở giữa hai người (nếu có) để không bị "treo"
        for (const request of [sent, received]) {
            if (request.exists && request.data().status === STATUS.PENDING) {
                tx.update(request.ref, {
                    status: STATUS.CANCELLED,
                    respondedAt: FieldValue.serverTimestamp(),
                });
            }
        }

        return { removed: friendship.exists };
    });
}

// ---------- Dọn dữ liệu khi xóa tài khoản ----------

// Gọi từ user_service.deleteUser. Xóa mọi thứ liên quan tới uid:
// bạn bè, lời mời (cả gửi lẫn nhận) và bộ đếm hạn mức.
// Chạy lại nhiều lần vẫn an toàn (không còn gì để xóa thì không làm gì).
// (Dữ liệu chặn do block_service.deleteAllBlockData dọn.) 
async function deleteAllFriendData(uid) {
    const snapshots = await Promise.all([
        friendshipsCollection().where('memberIds', 'array-contains', uid).get(),
        requestsCollection().where('fromUid', '==', uid).get(),
        requestsCollection().where('toUid', '==', uid).get(),
        quotaCollection().where('uid', '==', uid).get(),
    ]);

    const refs = snapshots.flatMap((snapshot) => snapshot.docs.map((doc) => doc.ref));

    // Chia lô vì mỗi batch ghi tối đa 500 thao tác
    for (let start = 0; start < refs.length; start += BATCH_LIMIT) {
        const batch = db.batch();
        refs.slice(start, start + BATCH_LIMIT).forEach((ref) => batch.delete(ref));
        await batch.commit();
    }
}

module.exports = {
    sendRequest,
    acceptRequest,
    declineRequest,
    cancelRequest,
    unfriend,
    deleteAllFriendData,
    friendshipId,// block_service dùng
    requestId, // block_service dùng
};