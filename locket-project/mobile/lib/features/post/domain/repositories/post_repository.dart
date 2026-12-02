import 'dart:io';

import '../../../../shared/models/public_profile.dart';
import '../entities/comment_model.dart';
import '../entities/post_model.dart';
import '../entities/post_page.dart';

abstract class PostRepository {
  Future<PostPage> fetchFeed({Object? startAfter, int limit});

  Future<PostPage> fetchUserPosts(
    String userId, {
    required bool isMine,
    Object? startAfter,
    int limit,
  });

  Future<PostModel> fetchPost(String postId);

  Future<String> createPost({
    required File image,
    required String caption,
    required PostVisibility visibility,
  });

  Future<void> updateCaption(String postId, String caption);

  Future<void> deletePost(String postId);

  Future<void> toggleReaction(String postId, ReactionType? newReaction);

  Stream<List<CommentModel>> streamComments(String postId);

  Future<void> addComment(String postId, String content);
}
