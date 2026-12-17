import 'package:cloud_firestore/cloud_firestore.dart';

/// ID của chat direct: hai uid sắp xếp alphabet rồi nối bằng "_".
/// PHẢI khớp với directChatId() ở backend (services/chat_service.js)
/// và cùng quy tắc với friendshipId().
String directChatId(String uidA, String uidB) {
  return ([uidA, uidB]..sort()).join('_');
}

enum ChatType {
  direct('direct'),
  group('group');

  const ChatType(this.value);

  final String value;

  /// Giá trị lạ hoặc thiếu thì coi là chat direct (loại đơn giản nhất).
  static ChatType fromString(String? value) {
    return ChatType.values.firstWhere(
      (type) => type.value == value,
      orElse: () => ChatType.direct,
    );
  }
}

/// Một phòng chat (collection chats).
/// Client chỉ ĐỌC các trường này. Việc tạo chat và đổi các cờ do backend Node.js làm.
class ChatModel {
  /// Độ dài tối đa của dòng xem trước tin cuối (khớp Security Rules).
  static const maxLastMessageLength = 200;

  final String id;
  final ChatType type;
  final List<String> memberIds;

  /// Nội dung xem trước của tin cuối. null nghĩa là chưa có tin nào.
  final String? lastMessage;
  final String? lastSenderId;
  final DateTime? lastMessageAt;

  /// true: một bên đã xóa tài khoản, không ai gửi thêm tin được.
  final bool isReadOnly;

  /// true: giữa hai người có chặn (một chiều hoặc hai chiều).
  final bool isBlocked;

  /// Chỉ dùng cho chat nhóm (Giai đoạn 6).
  final String? name;
  final String? photoUrl;

  const ChatModel({
    required this.id,
    required this.type,
    required this.memberIds,
    this.lastMessage,
    this.lastSenderId,
    this.lastMessageAt,
    this.isReadOnly = false,
    this.isBlocked = false,
    this.name,
    this.photoUrl,
  });

  factory ChatModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final memberIds = (data['memberIds'] as List?) ?? const [];

    return ChatModel(
      id: doc.id,
      type: ChatType.fromString(data['type'] as String?),
      memberIds: memberIds.whereType<String>().toList(),
      lastMessage: data['lastMessage'] as String?,
      lastSenderId: data['lastSenderId'] as String?,
      lastMessageAt: (data['lastMessageAt'] as Timestamp?)?.toDate(),
      isReadOnly: (data['readOnly'] as bool?) ?? false,
      isBlocked: (data['blocked'] as bool?) ?? false,
      name: data['name'] as String?,
      photoUrl: data['photoUrl'] as String?,
    );
  }

  bool get isDirect => type == ChatType.direct;

  /// Chat vừa được tạo nhưng chưa ai nhắn thì chưa có tin cuối.
  /// Danh sách chat sẽ ẩn những chat như vậy.
  bool get hasMessages => lastMessage != null;

  /// Không ai gửi được tin vào chat này (đã xóa tài khoản hoặc đang bị chặn).
  bool get isSendingLocked => isReadOnly || isBlocked;

  /// Uid của người còn lại trong chat direct, nhìn từ phía [myUid].
  /// Trả về null nếu không tìm thấy (dữ liệu chat bị hỏng).
  String? otherUid(String myUid) {
    for (final uid in memberIds) {
      if (uid != myUid) return uid;
    }
    return null;
  }
}
