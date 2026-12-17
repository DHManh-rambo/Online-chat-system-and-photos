import 'message_model.dart';

/// Một trang tin nhắn, sắp xếp MỚI NHẤT TRƯỚC.
class MessagePage {
  final List<MessageModel> messages;

  /// Mốc để tải trang cũ hơn. Giữ kiểu Object? để tầng domain
  /// không phụ thuộc Firestore (giống PostPage).
  final Object? lastDocument;

  /// Còn tin cũ hơn để tải thêm hay không.
  final bool hasMore;

  const MessagePage({
    required this.messages,
    required this.lastDocument,
    required this.hasMore,
  });
}
