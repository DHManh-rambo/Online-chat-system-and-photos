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
import '../../domain/entities/comment_model.dart';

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

  Future<PostPage> fetchFeed({DocumentSnapshot? startAfter, int limit = 10}) {
    return _guard(() async {
      final myUid = _auth.currentUser?.uid;
      if (myUid == null) throw PostException('Chưa đăng nhập');

      final query = _posts
          .where('isDeleted', isEqualTo: false)
          .where('visibility', isEqualTo: PostVisibility.public.value)
          .orderBy('createdAt', descending: true);

      final page = await _runQuery(query, startAfter, limit);
      final feedPosts = page.posts.where((p) => p.userId != myUid).toList();
      return PostPage(
        posts: await _withMyReactions(feedPosts),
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
      final page = await _runQuery(query, startAfter, limit);
      return PostPage(
        posts: await _withMyReactions(page.posts),
        lastDoc: page.lastDoc,
        hasMore: page.hasMore,
      );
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
      return (await _withMyReactions([post])).first;
    });
  }

  Future<List<PostModel>> _withMyReactions(List<PostModel> posts) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return posts;

    return Future.wait(
      posts.map((post) async {
        try {
          final doc = await _posts
              .doc(post.id)
              .collection('reactions')
              .doc(uid)
              .get();
          if (doc.exists) {
            final type = ReactionType.fromName(doc.data()?['type'] as String?);
            if (type != null) return post.copyWith(myReaction: type);
          }
        } catch (e) {
          debugPrint('Lỗi lấy reaction bài ${post.id}: $e');
        }
        return post;
      }),
    );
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
        try {
          await ref.set(data);
        } catch (e) {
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

  Future<void> toggleReaction(String postId, ReactionType? newReaction) {
    return _guard(() async {
      final uid = _requireUid();
      final postRef = _posts.doc(postId);
      final reactionRef = postRef.collection('reactions').doc(uid);

      await _firestore.runTransaction((tx) async {
        final postSnap = await tx.get(postRef);
        final reactionSnap = await tx.get(reactionRef);

        if (!postSnap.exists || postSnap.data()?['isDeleted'] == true) return;

        final current = reactionSnap.exists
            ? (reactionSnap.data()?['type'] as String?)
            : null;

        if (newReaction == null) {
          if (current == null) return;
          tx.delete(reactionRef);
          tx.update(postRef, {
            'reactionCount': FieldValue.increment(-1),
            'reactionCounts.$current': FieldValue.increment(-1),
          });
        } else if (newReaction.name == current) {
          return;
        } else if (current != null) {
          tx.update(reactionRef, {
            'type': newReaction.name,
            'createdAt': FieldValue.serverTimestamp(),
          });
          tx.update(postRef, {
            'reactionCounts.$current': FieldValue.increment(-1),
            'reactionCounts.${newReaction.name}': FieldValue.increment(1),
          });
        } else {
          tx.set(reactionRef, {
            'type': newReaction.name,
            'createdAt': FieldValue.serverTimestamp(),
          });
          tx.update(postRef, {
            'reactionCount': FieldValue.increment(1),
            'reactionCounts.${newReaction.name}': FieldValue.increment(1),
          });
        }
      });
    });
  }

  Stream<List<CommentModel>> streamComments(String postId) {
    return _posts
        .doc(postId)
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(CommentModel.fromDoc).toList());
  }

  Future<void> addComment(String postId, String content) {
    return _guard(() async {
      final uid = _requireUid();
      final cleanContent = content.trim();
      if (cleanContent.isEmpty)
        throw PostException('Bình luận không được để trống');

      final postRef = _posts.doc(postId);

      await _firestore.runTransaction((transaction) async {
        final commentRef = postRef.collection('comments').doc();
        transaction.set(commentRef, {
          'userId': uid,
          'content': cleanContent,
          'createdAt': FieldValue.serverTimestamp(),
        });
        transaction.update(postRef, {'commentCount': FieldValue.increment(1)});
      });
    });
  }
}
