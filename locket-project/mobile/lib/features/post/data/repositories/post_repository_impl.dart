import 'dart:io';

import '../../domain/entities/comment_model.dart';
import '../../domain/entities/post_model.dart';
import '../../domain/entities/post_page.dart';
import '../../domain/repositories/post_repository.dart';
import '../datasources/post_service.dart';

class PostRepositoryImpl implements PostRepository {
  final PostService _service;

  PostRepositoryImpl(this._service);

  @override
  Future<PostPage> fetchFeed({Object? startAfter, int limit = 10}) =>
      _service.fetchFeed(startAfter: startAfter as dynamic, limit: limit);

  @override
  Future<PostPage> fetchUserPosts(
    String userId, {
    required bool isMine,
    Object? startAfter,
    int limit = 12,
  }) => _service.fetchUserPosts(
    userId,
    isMine: isMine,
    startAfter: startAfter as dynamic,
    limit: limit,
  );

  @override
  Future<PostModel> fetchPost(String postId) => _service.fetchPost(postId);

  @override
  Future<String> createPost({
    required File image,
    required String caption,
    required PostVisibility visibility,
  }) => _service.createPost(
    image: image,
    caption: caption,
    visibility: visibility,
  );

  @override
  Future<void> updateCaption(String postId, String caption) =>
      _service.updateCaption(postId, caption);

  @override
  Future<void> deletePost(String postId) => _service.deletePost(postId);

  @override
  Future<void> toggleReaction(String postId, ReactionType? newReaction) =>
      _service.toggleReaction(postId, newReaction);

  @override
  Stream<List<CommentModel>> streamComments(String postId) =>
      _service.streamComments(postId);

  @override
  Future<void> addComment(String postId, String content) =>
      _service.addComment(postId, content);
}
