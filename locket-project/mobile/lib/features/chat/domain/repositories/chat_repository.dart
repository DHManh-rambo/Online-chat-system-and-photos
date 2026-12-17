import '../entities/chat_model.dart';
import '../entities/message_page.dart';

abstract class ChatRepository {
  // ---------- Ghi: đi qua Node.js ----------

  /// Tạo hoặc lấy chat direct với một người bạn. Trả về chatId.
  /// Chat chưa có thì backend kiểm tra: đang là bạn, không chặn nhau.
  /// Chat đã có thì trả về luôn (hủy kết bạn vẫn nhắn được).
  Future<String> openDirectChat(String otherUid);

  // ---------- Ghi: thẳng Firestore ----------

  /// Gửi tin nhắn văn bản. Ghi tin và cập nhật dòng tin cuối của chat
  /// trong cùng một lần (atomic).
  Future<void> sendTextMessage({
    required String chatId,
    required String senderUid,
    required String text,
  });

  // ---------- Đọc: thẳng Firestore, cập nhật realtime ----------

  /// Các chat của mình, tin mới nhất trước. Gồm cả chat chưa có tin nhắn
  /// (phía giao diện tự lọc bằng ChatModel.hasMessages).
  Stream<List<ChatModel>> watchMyChats(String myUid);

  /// Theo dõi một chat để biết cờ khóa gửi tin thay đổi theo thời gian thực.
  /// Phát null nếu chat không tồn tại.
  Stream<ChatModel?> watchChat(String chatId);

  /// [limit] tin MỚI NHẤT, cập nhật realtime (tin gửi và nhận đều hiện ở đây).
  Stream<MessagePage> watchLatestMessages(String chatId, {required int limit});

  /// Tải trang tin CŨ HƠN mốc [startAfter] (lấy từ MessagePage.lastDocument).
  Future<MessagePage> loadOlderMessages(
    String chatId, {
    required Object? startAfter,
    required int limit,
  });
}
