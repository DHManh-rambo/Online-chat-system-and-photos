import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/app_config.dart';
import '../../../../core/errors/post_exception.dart';
import '../../domain/entities/post_model.dart';
import '../../domain/entities/post_page.dart';
import 'cloudinary_upload_service.dart';

class PostService {
  PostService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    http.Client? client,
    CloudinaryUploadService? cloudinary,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _client = client ?? http.Client(),
       _cloudinary = cloudinary ?? CloudinaryUploadService();

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final http.Client _client;
  final CloudinaryUploadService _cloudinary;

  static const _requestTimeout = Duration(seconds: 30);
  static const _maxCaption = 300;

  CollectionReference<Map<String, dynamic>> get _posts =>
      _firestore.collection('posts');

  // ------------------------------------------------------------------
  // ĐỌC
  // ------------------------------------------------------------------

  Future<PostPage> fetchFeed({DocumentSnapshot? startAfter, int limit = 10}) {
    return _guard(() async {
      final myUid = _auth.currentUser?.uid;

      final query = _posts
          .where('isDeleted', isEqualTo: false)
          .where('visibility', isEqualTo: PostVisibility.public.value)
          .orderBy('createdAt', descending: true);

      final page = await _runQuery(query, startAfter, limit);

      return PostPage(
        posts: page.posts.where((p) => p.userId != myUid).toList(),
        lastDoc: page.lastDoc,
        hasMore: page.hasMore,
      );
    });
  }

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
  // GHI
  // ------------------------------------------------------------------

  /// Upload ảnh lên Cloudinary rồi ghi Firestore. Trả về id bài đăng.
  Future<String> createPost({
    required File image,
    required String caption,
    required PostVisibility visibility,
  }) {
    return _guard(() async {
      final uid = _requireUid();
      final cleanCaption = _validCaption(caption);
      if (visibility == PostVisibility.friends) {
        throw PostException('Chế độ "Bạn bè" chưa được hỗ trợ');
      }

      final uploaded = await _cloudinary.uploadPostImage(image);

      final ref = _posts.doc();
      final data = PostModel.buildCreateMap(
        userId: uid,
        imageUrl: _optimizedUrl(uploaded.secureUrl),
        imagePublicId: uploaded.publicId,
        width: uploaded.width,
        height: uploaded.height,
        caption: cleanCaption,
        visibility: visibility,
      );

      try {
        await ref.set(data);
      } on FirebaseException {
        // Thử lại một lần cho lỗi mạng chập chờn
        try {
          await ref.set(data);
        } catch (e) {
          // Ảnh đã lên Cloudinary nhưng không ghi được Firestore: chỉ log
          debugPrint('[PostService] orphan image ${uploaded.publicId}: $e');
          rethrow;
        }
      }
      return ref.id;
    });
  }

  Future<void> updateCaption(String postId, String caption) {
    return _guard(() async {
      _requireUid();
      await _posts.doc(postId).update({
        'caption': _validCaption(caption),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Xóa vẫn qua backend vì cần api_secret để xóa ảnh trên Cloudinary.
  Future<void> deletePost(String postId) {
    return _guard(() async {
      final token = await _idToken();
      final response = await _client
          .delete(
            Uri.parse('${AppConfig.apiBaseUrl}/api/posts/$postId'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(_requestTimeout);
      _decode(response);
    });
  }

  // ------------------------------------------------------------------
  // Tiện ích
  // ------------------------------------------------------------------

  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw PostException('Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại');
    }
    return uid;
  }

  String _validCaption(String caption) {
    final c = caption.trim();
    if (c.length > _maxCaption) {
      throw PostException('Caption tối đa $_maxCaption ký tự');
    }
    return c;
  }

  /// Thêm f_auto,q_auto để Cloudinary tự chọn định dạng/chất lượng nhẹ nhất.
  String _optimizedUrl(String secureUrl) =>
      secureUrl.replaceFirst('/upload/', '/upload/f_auto,q_auto/');

  Future<String> _idToken() async {
    final token = await _auth.currentUser?.getIdToken();
    if (token == null) {
      throw PostException('Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại');
    }
    return token;
  }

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
      debugPrint('[PostService] Firestore ${e.code}: ${e.message}');
      if (e.code == 'permission-denied') {
        throw PostException('Bạn không có quyền thực hiện thao tác này');
      }
      throw PostException('Không thể xử lý dữ liệu, vui lòng thử lại');
    } catch (e) {
      debugPrint('[PostService] $e');
      throw PostException('Đã có lỗi xảy ra, vui lòng thử lại');
    }
  }
}
