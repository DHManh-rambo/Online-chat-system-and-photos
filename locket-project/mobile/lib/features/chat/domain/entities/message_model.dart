import 'package:cloud_firestore/cloud_firestore.dart';

enum MessageType {
  text('text'),
  image('image'),

  /// Tin hệ thống do backend ghi, ví dụ "A đã thêm B" (dùng ở chat nhóm).
  system('system'),

  /// Tin đã bị xóa nội dung vì tài khoản người gửi bị xóa cứng.
  deleted('deleted');

  const MessageType(this.value);

  final String value;

  static MessageType fromString(String? value) {
    return MessageType.values.firstWhere(
      (type) => type.value == value,
      orElse: () => MessageType.text,
    );
  }
}

/// Một tin nhắn (chats/{chatId}/messages/{messageId}).
class MessageModel {
  /// Độ dài tối đa của một tin nhắn (khớp Security Rules).
  static const maxTextLength = 2000;

  final String id;
  final String senderId;
  final MessageType type;
  final String? text;
  final String? imageUrl;
  final String? replyToId;

  /// null khi tin vừa gửi và server chưa ghi nhận giờ.
  final DateTime? createdAt;

  /// true: tin còn nằm trong hàng chờ, chưa được server xác nhận.
  final bool isPending;

  const MessageModel({
    required this.id,
    required this.senderId,
    required this.type,
    this.text,
    this.imageUrl,
    this.replyToId,
    this.createdAt,
    this.isPending = false,
  });

  factory MessageModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};

    return MessageModel(
      id: doc.id,
      senderId: (data['senderId'] ?? '') as String,
      type: MessageType.fromString(data['type'] as String?),
      text: data['text'] as String?,
      imageUrl: data['imageUrl'] as String?,
      replyToId: data['replyToId'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      isPending: doc.metadata.hasPendingWrites,
    );
  }

  bool isSentBy(String uid) => senderId == uid;
}
