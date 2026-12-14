// services/block_service.js
//
// Nghiệp vụ chặn. Đây là NƠI DUY NHẤT được ghi vào blocks
// (Security Rules đặt write: false cho collection này).
//
// Dữ liệu:
//   blocks/{blockerUid_blockedUid}  { blockerUid, blockedUid, createdAt }
//   Chặn một chiều: A chặn B tạo blocks/A_B. Hai người chặn nhau thì có cả A_B và B_A.
//
// Hệ quả của việc chặn (xử lý ở đây hoặc ở service khác):
//   - Xóa friendships giữa hai người                 -> blockUser
//   - Hủy lời mời pending (cả hai chiều)             -> blockUser
//   - Bật cờ blocked trên chat direct (nếu có)       -> blockUser / unblockUser
//   - Không gửi / không nhận được lời mời kết bạn    -> friend_service đọc blocks
//   - Không thấy nhau khi tìm kiếm                   -> search_service (nhận hiddenUids)
//   - Giấu bài viết / trang cá nhân của nhau         -> Flutter lọc theo hiddenUids
//
// NGƯỜI BỊ CHẶN KHÔNG ĐƯỢC BIẾT MÌNH BỊ CHẶN:
//   Client chỉ được đọc các block do CHÍNH MÌNH tạo (xem Security Rules).
//   Phần "ai cần giấu khỏi tôi" do getHiddenUids trả về: gộp cả hai chiều thành
//   một danh sách uid KHÔNG có nhãn, nên không phân biệt được "tôi chặn họ" hay "họ chặn tôi".

const { FieldValue } = require('firebase-admin/firestore');
const { db } = require('../config/fire_base');
const { AppError } = require('../utils/app_error');
const { assertActiveUser } = require('./search_service');
const { friendshipId, requestId } = require('./friend_service');

const BATCH_LIMIT = 500; // Firestore: tối đa 500 thao tác mỗi batch

// Phải khớp với STATUS trong friend_service.js
const REQUEST_PENDING = 'pending';
const REQUEST_CANCELLED = 'cancelled';

// ---------- Truy cập collection và tạo ID ----------

function blocksCollection() {
    return db.collection('blocks');
}

function requestsCollection() {
    return db.collection('friend_requests');
}

function friendshipsCollection() {
    return db.collection('friendships');
}

function chatsCollection() {
    return db.collection('chats');
}

// ID chặn có hướng: blockerUid_blockedUid
function blockId(blockerUid, blockedUid) {
    return `${blockerUid}_${blockedUid}`;
}

// chatId của chat direct dùng cùng quy tắc với friendships (hai uid sắp xếp rồi nối)
const directChatId = friendshipId;

// ---------- 10. Chặn người dùng ----------

// Atomic: tạo block + xóa bạn bè + hủy lời mời pending + bật cờ blocked trên chat direct.
// Gọi lặp lại khi đã chặn rồi thì trả về thành công, không làm gì thêm.
async function blockUser(myUid, targetUid) {
    if (myUid === targetUid) {
        throw new AppError('Không thể tự chặn chính mình', 400, 'self_action');
    }

    await assertActiveUser(myUid);

    // Cho chặn cả tài khoản đang bị khóa (người chặn đã biết họ rồi, không lộ gì thêm),
    // nhưng uid không tồn tại thì báo lỗi.
    const targetDoc = await db.collection('users').doc(targetUid).get();
    if (!targetDoc.exists) {
        throw new AppError('Không tìm thấy người dùng', 404, 'user_not_found');
    }

    const blockRef = blocksCollection().doc(blockId(myUid, targetUid));
    const friendshipRef = friendshipsCollection().doc(friendshipId(myUid, targetUid));
    const sentRef = requestsCollection().doc(requestId(myUid, targetUid));
    const receivedRef = requestsCollection().doc(requestId(targetUid, myUid));
    const chatRef = chatsCollection().doc(directChatId(myUid, targetUid));

    return db.runTransaction(async (tx) => {
        // Đọc hết một lượt rồi mới ghi (yêu cầu của Firestore transaction)
        const [block, friendship, sent, received, chat] = await tx.getAll(
            blockRef,
            friendshipRef,
            sentRef,
            receivedRef,
            chatRef
        );

        if (block.exists) return { blocked: true };

        tx.set(blockRef, {
            blockerUid: myUid,
            blockedUid: targetUid,
            createdAt: FieldValue.serverTimestamp(),
        });

        // Đang là bạn thì xóa quan hệ bạn bè
        if (friendship.exists) tx.delete(friendshipRef);

        // Hủy lời mời đang chờ ở cả hai chiều
        for (const request of [sent, received]) {
            if (request.exists && request.data().status === REQUEST_PENDING) {
                tx.update(request.ref, {
                    status: REQUEST_CANCELLED,
                    respondedAt: FieldValue.serverTimestamp(),
                });
            }
        }

        // Có chat direct thì khóa gửi tin. Chưa có chat (chưa từng nhắn) thì bỏ qua:
        // khi tạo chat ở Giai đoạn 4 sẽ kiểm tra blocks nên không tạo được.
        if (chat.exists) tx.update(chatRef, { blocked: true });

        return { blocked: true };
    });
}

// ---------- 11. Bỏ chặn ----------

// Chỉ xóa block của mình. KHÔNG khôi phục bạn bè: hai người phải kết bạn lại.
// Cờ blocked của chat direct chỉ tắt khi người kia cũng không chặn mình.
// Gọi lặp lại khi chưa chặn thì trả về thành công.
async function unblockUser(myUid, targetUid) {
    if (myUid === targetUid) {
        throw new AppError('Dữ liệu không hợp lệ', 400, 'self_action');
    }

    const myBlockRef = blocksCollection().doc(blockId(myUid, targetUid));
    const theirBlockRef = blocksCollection().doc(blockId(targetUid, myUid));
    const chatRef = chatsCollection().doc(directChatId(myUid, targetUid));

    return db.runTransaction(async (tx) => {
        const [myBlock, theirBlock, chat] = await tx.getAll(myBlockRef, theirBlockRef, chatRef);

        if (!myBlock.exists) return { blocked: false };

        tx.delete(myBlockRef);

        // Người kia vẫn đang chặn mình thì chat vẫn phải bị khóa
        if (!theirBlock.exists && chat.exists) tx.update(chatRef, { blocked: false });

        return { blocked: false };
    });
}

// ---------- Danh sách cần giấu ----------

// Trả về Set uid mà người dùng này KHÔNG được thấy (và ngược lại):
// gồm cả người mình đã chặn lẫn người đã chặn mình, gộp lại, không phân biệt.
// Dùng cho: lọc kết quả tìm kiếm (server) và lọc feed / trang cá nhân (client).
async function getHiddenUids(uid) {
    const [blockedByMe, blockedMe] = await Promise.all([
        blocksCollection().where('blockerUid', '==', uid).select('blockedUid').get(),
        blocksCollection().where('blockedUid', '==', uid).select('blockerUid').get(),
    ]);

    const hiddenUids = new Set();
    blockedByMe.forEach((doc) => hiddenUids.add(doc.data().blockedUid));
    blockedMe.forEach((doc) => hiddenUids.add(doc.data().blockerUid));
    return hiddenUids;
}

// ---------- Dọn dữ liệu khi xóa tài khoản ----------

// Gọi từ user_service.deleteUser. Xóa mọi block liên quan tới uid (cả hai chiều).
// Chạy lại nhiều lần vẫn an toàn.
// Cờ blocked trên chat sẽ do Giai đoạn 8 (vòng đời tài khoản) xử lý cùng với chat.
async function deleteAllBlockData(uid) {
    const [asBlocker, asBlocked] = await Promise.all([
        blocksCollection().where('blockerUid', '==', uid).get(),
        blocksCollection().where('blockedUid', '==', uid).get(),
    ]);

    const refs = [...asBlocker.docs, ...asBlocked.docs].map((doc) => doc.ref);

    // Chia lô vì mỗi batch ghi tối đa 500 thao tác
    for (let start = 0; start < refs.length; start += BATCH_LIMIT) {
        const batch = db.batch();
        refs.slice(start, start + BATCH_LIMIT).forEach((ref) => batch.delete(ref));
        await batch.commit();
    }
}

module.exports = { blockUser, unblockUser, getHiddenUids, deleteAllBlockData };