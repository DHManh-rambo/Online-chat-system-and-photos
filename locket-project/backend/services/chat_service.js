// services/chat_service.js
//
// Nghiệp vụ chat. Đây là NƠI DUY NHẤT được TẠO chat và các trường quan hệ của chat
// (Security Rules không cho client tạo chat hay sửa memberIds, readOnly, blocked...).
// Client chỉ gửi tin và cập nhật lastMessage* (xem firestore.rules).
//
// Dữ liệu:
//   chats/{chatId}               { type, memberIds[], adminIds[], name, photoUrl, createdBy,
//                                  lastMessage, lastSenderId, lastMessageAt,
//                                  readOnly, blocked, createdAt }
//   chats/{chatId}/members/{uid} { lastReadAt, hidden, hiddenAt, clearedAt }
//
// Chat direct: chatId = hai uid sắp xếp alphabet rồi nối "_" (cùng quy tắc với friendships),
// nên cùng một cặp người luôn ra cùng một phòng, không thể tạo trùng.
//
// Giai đoạn này mới có chat direct. Chat nhóm sẽ thêm ở Giai đoạn 6.

const { FieldValue } = require('firebase-admin/firestore');
const { db } = require('../config/fire_base');
const { AppError } = require('../utils/app_error');
const { assertActiveUser, findSearchableUids } = require('./search_service');
const { friendshipId } = require('./friend_service');

const CHAT_TYPE = {
    DIRECT: 'direct',
    GROUP: 'group',
};

// Dùng chung cho mọi lý do "không mở được chat" (không tồn tại, bị khóa, bị chặn...)
// để không lộ tài khoản nào tồn tại hay ai đã chặn mình.
const UNAVAILABLE_MESSAGE = 'Không thể nhắn tin với người dùng này';

// ---------- Truy cập collection và tạo ID ----------

function chatsCollection() {
    return db.collection('chats');
}

function friendshipsCollection() {
    return db.collection('friendships');
}

function blocksCollection() {
    return db.collection('blocks');
}

// chatId của chat direct dùng cùng quy tắc với friendships
const directChatId = friendshipId;

// ID chặn có hướng: blockerUid_blockedUid (khớp block_service)
function blockId(blockerUid, blockedUid) {
    return `${blockerUid}_${blockedUid}`;
}

// ---------- Hàm phụ ----------

function unavailableError() {
    return new AppError(UNAVAILABLE_MESSAGE, 400, 'chat_unavailable');
}

// Người kia phải "tìm thấy được": active, không phải admin, Auth chưa bị khóa.
// (Giống assertUserAvailable bên friend_service.)
async function assertUserAvailable(uid) {
    const availableUids = await findSearchableUids([uid]);
    if (!availableUids.has(uid)) throw unavailableError();
}

// Ghi chat direct mới vào transaction. Chỉ GHI, phải gọi sau khi đã đọc xong.
function createDirectChatInTransaction(tx, { chatRef, myUid, otherUid }) {
    const memberIds = [myUid, otherUid].sort();

    tx.set(chatRef, {
        type: CHAT_TYPE.DIRECT,
        memberIds,
        adminIds: [],            // chat direct không có admin
        name: null,
        photoUrl: null,
        createdBy: myUid,
        lastMessage: null,       // client ẩn chat chưa có tin nhắn khỏi danh sách
        lastSenderId: null,
        // Có sẵn lastMessageAt để query "danh sách chat" (orderBy lastMessageAt) thấy được chat này
        lastMessageAt: FieldValue.serverTimestamp(),
        readOnly: false,
        blocked: false,
        createdAt: FieldValue.serverTimestamp(),
    });

    // Trạng thái riêng của từng người, client chỉ được sửa doc của chính mình
    for (const uid of memberIds) {
        tx.set(chatRef.collection('members').doc(uid), {
            lastReadAt: FieldValue.serverTimestamp(),
            hidden: false,
            hiddenAt: null,
            clearedAt: null,
        });
    }
}

// ---------- 12. Tạo hoặc lấy chat direct ----------

// Trả về { chatId, created }.
//   - Chat đã có: trả về luôn, KHÔNG kiểm tra lại bạn bè / chặn.
//     (Hủy kết bạn vẫn nhắn được. Nếu đang bị chặn, cờ blocked trên chat sẽ khóa ô nhập.)
//   - Chưa có: bắt buộc đang là bạn và không chặn nhau ở chiều nào mới được tạo.
async function openDirectChat(myUid, otherUid) {
    if (myUid === otherUid) {
        throw new AppError('Không thể nhắn tin cho chính mình', 400, 'self_chat');
    }

    // Gọi Auth / tra người dùng làm TRƯỚC transaction (transaction có thể bị chạy lại)
    await assertActiveUser(myUid);
    await assertUserAvailable(otherUid);

    const chatRef = chatsCollection().doc(directChatId(myUid, otherUid));

    return db.runTransaction(async (tx) => {
        // Đọc hết một lượt rồi mới ghi (yêu cầu của Firestore transaction)
        const [chat, friendship, blockedByMe, blockedMe] = await tx.getAll(
            chatRef,
            friendshipsCollection().doc(friendshipId(myUid, otherUid)),
            blocksCollection().doc(blockId(myUid, otherUid)),
            blocksCollection().doc(blockId(otherUid, myUid))
        );

        if (chat.exists) return { chatId: chat.id, created: false };

        // Chặn ở bất kỳ chiều nào: thông báo chung, không nói ai chặn ai
        if (blockedByMe.exists || blockedMe.exists) throw unavailableError();

        if (!friendship.exists) {
            throw new AppError('Bạn cần kết bạn trước khi nhắn tin', 403, 'not_friends');
        }

        createDirectChatInTransaction(tx, { chatRef, myUid, otherUid });
        return { chatId: chatRef.id, created: true };
    });
}

module.exports = {
    openDirectChat,
    directChatId,
};