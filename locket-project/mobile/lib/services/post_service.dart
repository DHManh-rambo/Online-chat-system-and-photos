import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/config/app_config.dart';
import '../core/errors/post_exception.dart';
import '../models/post_model.dart';
import '../models/public_profile.dart';

/// Một trang kết quả. Giữ [lastDoc] để tải trang kế tiếp (startAfterDocument).
class PostPage {
  final List<PostModel> posts;
  final DocumentSnapshot? lastDoc;
  final bool hasMore;

  const PostPage({
    required this.posts,
    required this.lastDoc,
    required this.hasMore,
  });
}

class PostService {
  PostService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    http.Client? client,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _client = client ?? http.Client();

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final http.Client _client;

  static const _requestTimeout = Duration(seconds: 30);
  static const _uploadTimeout = Duration(seconds: 60);
  static const _profileChunkSize = 50; // khớp giới hạn của backend

  CollectionReference<Map<String, dynamic>> get _posts =>
      _firestore.collection('posts');

  // ------------------------------------------------------------------
  // ĐỌC (trực tiếp từ Firestore, Rules kiểm soát quyền)
  // ------------------------------------------------------------------

  /// Feed: bài công khai của NGƯỜI KHÁC, mới nhất trước.
  /// Bài của chính mình xem ở trang cá nhân.
  /// Cần composite index: isDeleted, visibility, createdAt (desc).
  Future<PostPage> fetchFeed({DocumentSnapshot? startAfter, int limit = 10}) {
    return _guard(() async {
      final myUid = _auth.currentUser?.uid;

      final query = _posts
          .where('isDeleted', isEqualTo: false)
          .where('visibility', isEqualTo: PostVisibility.public.value)
          .orderBy('createdAt', descending: true);

      final page = await _runQuery(query, startAfter, limit);

      // Firestore không lọc "userId != me" được cùng orderBy khác trường,
      // nên lọc ở client. hasMore dựa trên số doc gốc, không bị ảnh hưởng.
      return PostPage(
        posts: page.posts.where((p) => p.userId != myUid).toList(),
        lastDoc: page.lastDoc,
        hasMore: page.hasMore,
      );
    });
  }

  /// Lịch sử đăng ảnh của [userId]. Xem người khác thì chỉ thấy bài công khai.
  /// Cần composite index: userId, isDeleted, createdAt (desc)
  /// và (khi xem người khác) userId, isDeleted, visibility, createdAt (desc).
  Future<PostPage> fetchUserPosts(
    String userId, {
    required bool isMine,
    DocumentSnapshot? startAfter,
    int limit = 12,
  }) {
    return _guard(() async {
      Query<Map<String, dynamic>> query = _posts
          .where('userId', isEqualTo: userId)
          .where('isDeleted', isEqualTo: false);

      if (!isMine) {
        query = query.where(
          'visibility',
          isEqualTo: PostVisibility.public.value,
        );
      }

      query = query.orderBy('createdAt', descending: true);
      return _runQuery(query, startAfter, limit);
    });
  }

  Future<PostModel> fetchPost(String postId) {
    return _guard(() async {
      final doc = await _posts.doc(postId).get();
      if (!doc.exists) {
        throw PostException('Bài đăng không tồn tại hoặc đã bị xóa');
      }
      final post = PostModel.fromDoc(doc);
      if (post.isDeleted) {
        throw PostException('Bài đăng không tồn tại hoặc đã bị xóa');
      }
      return post;
    });
  }

  Future<PostPage> _runQuery(
    Query<Map<String, dynamic>> query,
    DocumentSnapshot? startAfter,
    int limit,
  ) async {
    var q = query.limit(limit);
    if (startAfter != null) q = q.startAfterDocument(startAfter);

    final snapshot = await q.get();
    return PostPage(
      posts: snapshot.docs.map(PostModel.fromDoc).toList(),
      lastDoc: snapshot.docs.isEmpty ? startAfter : snapshot.docs.last,
      hasMore: snapshot.docs.length == limit,
    );
  }

  // ------------------------------------------------------------------
  // GHI (qua backend, kèm ID token; backend gán userId từ token)
  // ------------------------------------------------------------------

  /// Đăng ảnh. Trả về id bài vừa tạo.
  Future<String> createPost({
    required File image,
    required String caption,
    required PostVisibility visibility,
  }) {
    return _guard(() async {
      final token = await _idToken();

      final request = http.MultipartRequest('POST', _uri('/api/posts'))
        ..headers['Authorization'] = 'Bearer $token'
        ..fields['caption'] = caption
        ..fields['visibility'] = visibility.value
        ..files.add(
          await http.MultipartFile.fromPath(
            'image',
            image.path,
            contentType: http.MediaType('image', 'jpeg'),
          ),
        );

      final streamed = await _client.send(request).timeout(_uploadTimeout);
      final response = await http.Response.fromStream(streamed);
      final body = _decode(response);

      return (body['data'] as Map<String, dynamic>)['id'] as String;
    });
  }

  Future<void> updateCaption(String postId, String caption) {
    return _guard(() async {
      final token = await _idToken();
      final response = await _client
          .patch(
            _uri('/api/posts/$postId'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'caption': caption}),
          )
          .timeout(_requestTimeout);
      _decode(response);
    });
  }

  Future<void> deletePost(String postId) {
    return _guard(() async {
      final token = await _idToken();
      final response = await _client
          .delete(
            _uri('/api/posts/$postId'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(_requestTimeout);
      _decode(response);
    });
  }

  // ------------------------------------------------------------------
  // PROFILES (tên + avatar công khai)
  // ------------------------------------------------------------------

  /// Lấy tên và avatar theo lô. Trả về map uid -> profile.
  Future<Map<String, PublicProfile>> fetchProfiles(Iterable<String> uids) {
    return _guard(() async {
      final ids = uids.toSet().toList();
      final result = <String, PublicProfile>{};
      if (ids.isEmpty) return result;

      final token = await _idToken();

      for (var i = 0; i < ids.length; i += _profileChunkSize) {
        final chunk = ids.sublist(
          i,
          i + _profileChunkSize > ids.length
              ? ids.length
              : i + _profileChunkSize,
        );

        final uri = Uri.parse(
          '${AppConfig.apiBaseUrl}/api/profiles',
        ).replace(queryParameters: {'ids': chunk.join(',')});

        final response = await _client
            .get(uri, headers: {'Authorization': 'Bearer $token'})
            .timeout(_requestTimeout);
        final body = _decode(response);

        for (final item in (body['data'] as List)) {
          final profile = PublicProfile.fromMap(item as Map<String, dynamic>);
          result[profile.uid] = profile;
        }
      }
      return result;
    });
  }

  // ------------------------------------------------------------------
  // Tiện ích
  // ------------------------------------------------------------------

  Uri _uri(String path) => Uri.parse('${AppConfig.apiBaseUrl}$path');

  Future<String> _idToken() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw PostException('Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại');
    }
    final token = await user.getIdToken();
    if (token == null) {
      throw PostException('Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại');
    }
    return token;
  }

  /// Đọc JSON từ backend, ném PostException với message tiếng Việt của backend.
  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> body = {};
    try {
      body =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {}

    final ok = response.statusCode >= 200 && response.statusCode < 300;
    if (ok && body['success'] == true) return body;

    throw PostException(
      (body['message'] as String?) ??
          'Máy chủ trả về lỗi (${response.statusCode})',
    );
  }

  /// Gom mọi lỗi kỹ thuật thành PostException để ViewModel chỉ cần bắt một loại.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostException {
      rethrow;
    } on TimeoutException {
      throw PostException('Máy chủ phản hồi quá lâu, vui lòng thử lại');
    } on SocketException {
      throw PostException('Không kết nối được máy chủ');
    } on http.ClientException {
      throw PostException('Không kết nối được máy chủ');
    } on FirebaseException catch (e) {
      // Lỗi thiếu index sẽ nằm trong e.message kèm link tạo index.
      debugPrint('[PostService] Firestore ${e.code}: ${e.message}');
      if (e.code == 'permission-denied') {
        throw PostException('Bạn không có quyền xem nội dung này');
      }
      throw PostException('Không thể tải dữ liệu, vui lòng thử lại');
    } catch (e) {
      debugPrint('[PostService] $e');
      throw PostException('Đã có lỗi xảy ra, vui lòng thử lại');
    }
  }
}
