import '../../../../shared/models/friend_request.dart';

abstract class FriendRepository {
  // ---------- Ghi: đi qua Node.js ----------

  /// Gửi lời mời. Trả về true nếu được TỰ ĐỘNG CHẤP NHẬN
  /// (người kia đã gửi cho mình từ trước), false nếu lời mời đang chờ.
  Future<bool> sendRequest(String toUid);

  Future<void> acceptRequest(String requestId);
  Future<void> declineRequest(String requestId);
  Future<void> cancelRequest(String requestId);
  Future<void> unfriend(String otherUid);

  // ---------- Đọc: thẳng Firestore, cập nhật realtime ----------

  /// Uid của tất cả bạn bè.
  Stream<List<String>> watchFriendUids(String myUid);

  /// Lời mời đang chờ: đã nhận / đã gửi.
  Stream<List<FriendRequest>> watchIncoming(String myUid);
  Stream<List<FriendRequest>> watchOutgoing(String myUid);

  /// Hai người có phải bạn bè không (dùng cho nút Kết bạn).
  Stream<bool> watchIsFriend(String myUid, String otherUid);

  /// Trạng thái lời mời fromUid -> toUid ('pending', 'declined'...).
  /// null nếu chưa từng có lời mời.
  Stream<String?> watchRequestStatus(String fromUid, String toUid);
  // ---------- Chặn ----------

  /// Chặn một người: xóa bạn bè, hủy lời mời pending, họ không tìm thấy / kết bạn được với mình.
  Future<void> blockUser(String targetUid);

  /// Bỏ chặn. KHÔNG tự khôi phục bạn bè, hai người phải kết bạn lại.
  Future<void> unblockUser(String targetUid);

  /// Uid cần giấu khỏi mình, gộp CẢ HAI CHIỀU chặn và KHÔNG có nhãn
  /// (người bị chặn không biết mình bị chặn). Dùng để lọc feed, bình luận...
  Future<Set<String>> fetchHiddenUids();

  /// Uid những người MÌNH đã chặn, mới nhất trước.
  Stream<List<String>> watchBlockedUids(String myUid);

  /// Mình có đang chặn người này không (dùng cho nút Bỏ chặn).
  /// Chỉ đọc được block do CHÍNH MÌNH tạo, nên không thể hỏi "họ có chặn mình không".
  Stream<bool> watchIsBlockedByMe(String myUid, String otherUid);
}
