import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/app_config.dart';
import '../../../../core/errors/chat_exception.dart';
import '../../domain/entities/chat_model.dart';
import '../../domain/entities/message_model.dart';
import '../../domain/entities/message_page.dart';

/// - TẠO chat: gọi API Node.js /api/chats/... (Security Rules cấm client tự tạo chat).
/// - GỬI TIN và ĐỌC: làm việc thẳng với Firestore để giao diện cập nhật realtime.
class ChatService {
  ChatService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    http.Client? client,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _client = client ?? http.Client();

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final http.Client _client;

  static const _requestTimeout = Duration(seconds: 15);

  // ---------- Truy cập collection ----------

  CollectionReference<Map<String, dynamic>> get _chatsCollection =>
      _firestore.collection('chats');

  CollectionReference<Map<String, dynamic>> _messagesCollection(
    String chatId,
  ) => _chatsCollection.doc(chatId).collection('messages');

  // ---------- Ghi (qua API) ----------

  Future<String> openDirectChat(String otherUid) async {
    final data = await _callApi('POST', '/api/chats/direct', {
      'otherUid': otherUid,
    });

    final chatId = data['chatId'];
    if (chatId is! String || chatId.isEmpty) {
      throw ChatException('Phản hồi từ máy chủ không hợp lệ');
    }
    return chatId;
  }

  // ---------- Ghi (thẳng Firestore) ----------

  /// Ghi tin nhắn và cập nhật tin cuối của chat bằng một WriteBatch.
  ///
  /// Security Rules yêu cầu:
  ///   - createdAt của tin và lastMessageAt của chat đều là giờ server
  ///   - lastMessage tối đa 200 ký tự
  ///   - chat không bị khóa (readOnly / blocked)
  Future<void> sendTextMessage({
    required String chatId,
    required String senderUid,
    required String text,
  }) async {
    final trimmedText = text.trim();
    if (trimmedText.isEmpty) {
      throw ChatException('Tin nhắn không được để trống');
    }
    if (trimmedText.length > MessageModel.maxTextLength) {
      throw ChatException(
        'Tin nhắn quá dài (tối đa ${MessageModel.maxTextLength} ký tự)',
      );
    }

    final chatReference = _chatsCollection.doc(chatId);
    final messageReference = _messagesCollection(chatId).doc();

    final batch = _firestore.batch();
    batch.set(messageReference, {
      'senderId': senderUid,
      'type': MessageType.text.value,
      'text': trimmedText,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(chatReference, {
      'lastMessage': _toPreview(trimmedText),
      'lastSenderId': senderUid,
      'lastMessageAt': FieldValue.serverTimestamp(),
    });

    try {
      await batch.commit();
    } on FirebaseException catch (error) {
      throw _toChatException(error);
    }
  }

  /// Cắt gọn nội dung để làm dòng xem trước (Rules giới hạn 200 ký tự).
  String _toPreview(String text) {
    if (text.length <= ChatModel.maxLastMessageLength) return text;
    return text.substring(0, ChatModel.maxLastMessageLength);
  }

  ChatException _toChatException(FirebaseException error) {
    if (error.code == 'permission-denied') {
      // Hai nguyên nhân thường gặp: chat bị khóa (chặn / tài khoản đã xóa)
      // hoặc không còn là thành viên. Không nói rõ để không lộ ai chặn ai.
      return ChatException('Không thể gửi tin nhắn trong cuộc trò chuyện này');
    }
    debugPrint('[ChatService] ${error.code}: ${error.message}');
    return ChatException('Gửi tin nhắn thất bại, vui lòng thử lại');
  }

  // ---------- Đọc (Firestore) ----------

  // Cần composite index: memberIds (array-contains) + lastMessageAt giảm dần.
  Stream<List<ChatModel>> watchMyChats(String myUid) {
    return _chatsCollection
        .where('memberIds', arrayContains: myUid)
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(ChatModel.fromDoc).toList());
  }

  Stream<ChatModel?> watchChat(String chatId) {
    return _chatsCollection
        .doc(chatId)
        .snapshots()
        .map((doc) => doc.exists ? ChatModel.fromDoc(doc) : null);
  }

  /// includeMetadataChanges: để giao diện biết lúc tin vừa gửi được server xác nhận
  /// (isPending chuyển từ true sang false).
  Stream<MessagePage> watchLatestMessages(String chatId, {required int limit}) {
    return _messagesCollection(chatId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) => _toMessagePage(snapshot, limit: limit));
  }

  Future<MessagePage> loadOlderMessages(
    String chatId, {
    required Object? startAfter,
    required int limit,
  }) async {
    var query = _messagesCollection(
      chatId,
    ).orderBy('createdAt', descending: true);

    if (startAfter is DocumentSnapshot) {
      query = query.startAfterDocument(startAfter);
    }

    final snapshot = await query.limit(limit).get();
    return _toMessagePage(snapshot, limit: limit);
  }

  MessagePage _toMessagePage(
    QuerySnapshot<Map<String, dynamic>> snapshot, {
    required int limit,
  }) {
    final documents = snapshot.docs;
    return MessagePage(
      messages: documents.map(MessageModel.fromDoc).toList(),
      lastDocument: documents.isEmpty ? null : documents.last,
      // Đủ một trang đầy thì có thể còn tin cũ hơn
      hasMore: documents.length >= limit,
    );
  }

  // ---------- HTTP ----------

  /// Gọi API kèm ID token. Trả về phần `data` của phản hồi.
  Future<Map<String, dynamic>> _callApi(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) {
    return _guard(() async {
      final token = await _idToken();

      final request = http.Request(
        method,
        Uri.parse('${AppConfig.apiBaseUrl}$path'),
      )..headers['Authorization'] = 'Bearer $token';

      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }

      final streamed = await _client.send(request).timeout(_requestTimeout);
      final response = await http.Response.fromStream(streamed);

      final decoded = _decodeResponse(response);
      return decoded['data'] as Map<String, dynamic>? ?? const {};
    });
  }

  Future<String> _idToken() async {
    final token = await _auth.currentUser?.getIdToken();
    if (token == null) {
      throw ChatException('Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại');
    }
    return token;
  }

  /// Backend luôn trả { success, data } hoặc { success: false, message }.
  Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic> body = {};
    try {
      body =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {}

    final isSuccessStatus =
        response.statusCode >= 200 && response.statusCode < 300;
    if (isSuccessStatus && body['success'] == true) return body;

    throw ChatException(
      (body['message'] as String?) ??
          'Máy chủ trả về lỗi (${response.statusCode})',
    );
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ChatException {
      rethrow;
    } on TimeoutException {
      throw ChatException('Máy chủ phản hồi quá lâu, vui lòng thử lại');
    } on SocketException {
      throw ChatException('Không kết nối được máy chủ');
    } on http.ClientException {
      throw ChatException('Không kết nối được máy chủ');
    } catch (error) {
      debugPrint('[ChatService] $error');
      throw ChatException('Đã có lỗi xảy ra, vui lòng thử lại');
    }
  }
}
