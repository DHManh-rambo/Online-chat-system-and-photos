import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/app_config.dart';
import '../../../../core/errors/friend_exception.dart';
import '../../../../shared/models/friend_request.dart';

/// - GHI: gọi API Node.js /api/friends/... (Security Rules cấm client tự ghi).
/// - ĐỌC: lắng nghe Firestore để giao diện cập nhật realtime.
class FriendService {
  FriendService({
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

  // ---------- Ghi (qua API) ----------

  Future<bool> sendRequest(String toUid) async {
    final data = await _call('POST', '/api/friends/requests', {'toUid': toUid});
    return data['status'] == 'accepted';
  }

  Future<void> acceptRequest(String requestId) =>
      _call('POST', '/api/friends/requests/$requestId/accept');

  Future<void> declineRequest(String requestId) =>
      _call('POST', '/api/friends/requests/$requestId/decline');

  Future<void> cancelRequest(String requestId) =>
      _call('POST', '/api/friends/requests/$requestId/cancel');

  Future<void> unfriend(String otherUid) =>
      _call('DELETE', '/api/friends/$otherUid');
  // ---------- Chặn: ghi (qua API) ----------

  Future<void> blockUser(String targetUid) =>
      _call('POST', '/api/blocks/$targetUid');

  Future<void> unblockUser(String targetUid) =>
      _call('DELETE', '/api/blocks/$targetUid');

  /// Backend gộp cả hai chiều chặn thành một danh sách không nhãn.
  Future<Set<String>> fetchHiddenUids() async {
    final data = await _call('GET', '/api/blocks/hidden');
    final hiddenUids = (data['hiddenUids'] as List?) ?? const [];
    return hiddenUids.whereType<String>().toSet();
  }
  // ---------- Đọc (Firestore) ----------

  Stream<List<String>> watchFriendUids(String myUid) {
    return _firestore
        .collection('friendships')
        .where('memberIds', arrayContains: myUid)
        .snapshots()
        .map((snapshot) {
          final friendUids = <String>[];
          for (final doc in snapshot.docs) {
            final memberIds = (doc.data()['memberIds'] as List?) ?? const [];
            // memberIds gồm 2 uid: mình và bạn, lấy uid còn lại
            friendUids.addAll(
              memberIds.whereType<String>().where((uid) => uid != myUid),
            );
          }
          return friendUids;
        });
  }

  Stream<List<FriendRequest>> watchIncoming(String myUid) =>
      _watchPendingRequests(field: 'toUid', myUid: myUid);

  Stream<List<FriendRequest>> watchOutgoing(String myUid) =>
      _watchPendingRequests(field: 'fromUid', myUid: myUid);

  // Cần composite index: (toUid | fromUid) + status + createdAt giảm dần
  Stream<List<FriendRequest>> _watchPendingRequests({
    required String field,
    required String myUid,
  }) {
    return _firestore
        .collection('friend_requests')
        .where(field, isEqualTo: myUid)
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(FriendRequest.fromDoc).toList());
  }

  Stream<bool> watchIsFriend(String myUid, String otherUid) {
    return _firestore
        .collection('friendships')
        .doc(friendshipId(myUid, otherUid))
        .snapshots()
        .map((doc) => doc.exists);
  }

  Stream<String?> watchRequestStatus(String fromUid, String toUid) {
    return _firestore
        .collection('friend_requests')
        .doc(friendRequestId(fromUid, toUid))
        .snapshots()
        .map((doc) => doc.data()?['status'] as String?);
  }
  // ---------- Chặn: đọc (Firestore) ----------

  // Rules chỉ cho đọc block do CHÍNH MÌNH tạo (blockerUid == mình).
  // Cần composite index: blockerUid tăng dần + createdAt giảm dần.
  Stream<List<String>> watchBlockedUids(String myUid) {
    return _firestore
        .collection('blocks')
        .where('blockerUid', isEqualTo: myUid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              if (doc.data()['blockedUid'] is String)
                doc.data()['blockedUid'] as String,
          ],
        );
  }

  Stream<bool> watchIsBlockedByMe(String myUid, String otherUid) {
    return _firestore
        .collection('blocks')
        .doc(blockId(myUid, otherUid))
        .snapshots()
        .map((doc) => doc.exists);
  }
  // ---------- HTTP ----------

  /// Gọi API kèm ID token. Trả về phần `data` của phản hồi.
  Future<Map<String, dynamic>> _call(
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

      final decoded = _decode(response);
      return decoded['data'] as Map<String, dynamic>? ?? const {};
    });
  }

  Future<String> _idToken() async {
    final token = await _auth.currentUser?.getIdToken();
    if (token == null) {
      throw FriendException(
        'Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại',
      );
    }
    return token;
  }

  /// Backend luôn trả { success, data } hoặc { success: false, message }.
  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> body = {};
    try {
      body =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {}

    final ok = response.statusCode >= 200 && response.statusCode < 300;
    if (ok && body['success'] == true) return body;

    throw FriendException(
      (body['message'] as String?) ??
          'Máy chủ trả về lỗi (${response.statusCode})',
    );
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FriendException {
      rethrow;
    } on TimeoutException {
      throw FriendException('Máy chủ phản hồi quá lâu, vui lòng thử lại');
    } on SocketException {
      throw FriendException('Không kết nối được máy chủ');
    } on http.ClientException {
      throw FriendException('Không kết nối được máy chủ');
    } catch (e) {
      debugPrint('[FriendService] $e');
      throw FriendException('Đã có lỗi xảy ra, vui lòng thử lại');
    }
  }
}
