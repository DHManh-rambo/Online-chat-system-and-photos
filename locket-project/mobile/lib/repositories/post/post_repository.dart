import 'dart:io';

import '../../models/post_model.dart';
import '../../models/public_profile.dart';
import '../../services/post_service.dart';

class PostRepository {
  final PostService _service;

  PostRepository(this._service);

  Future<PostPage> fetchFeed({dynamic startAfter, int limit = 10}) =>
      _service.fetchFeed(startAfter: startAfter, limit: limit);

  Future<PostPage> fetchUserPosts(
    String userId, {
    required bool isMine,
    dynamic startAfter,
    int limit = 12,
  }) => _service.fetchUserPosts(
    userId,
    isMine: isMine,
    startAfter: startAfter,
    limit: limit,
  );

  Future<PostModel> fetchPost(String postId) => _service.fetchPost(postId);

  Future<String> createPost({
    required File image,
    required String caption,
    required PostVisibility visibility,
  }) => _service.createPost(
    image: image,
    caption: caption,
    visibility: visibility,
  );

  Future<void> updateCaption(String postId, String caption) =>
      _service.updateCaption(postId, caption);

  Future<void> deletePost(String postId) => _service.deletePost(postId);

  Future<Map<String, PublicProfile>> fetchProfiles(Iterable<String> uids) =>
      _service.fetchProfiles(uids);
}
