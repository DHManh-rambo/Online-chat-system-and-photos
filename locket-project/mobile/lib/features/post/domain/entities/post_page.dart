import 'post_model.dart';

/// Một trang kết quả.
/// [lastDoc] là "con trỏ" mờ (opaque) — presentation không cần biết kiểu
/// cụ thể, chỉ cần truyền lại cho lần gọi `fetchFeed` kế tiếp.
class PostPage {
  final List<PostModel> posts;
  final Object? lastDoc;
  final bool hasMore;

  const PostPage({
    required this.posts,
    required this.lastDoc,
    required this.hasMore,
  });
}
