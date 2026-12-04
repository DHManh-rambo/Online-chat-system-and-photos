import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../../../../core/errors/post_exception.dart';
import '../../../post/domain/entities/post_model.dart';
import '../../../post/domain/entities/post_page.dart';
import '../../../post/domain/repositories/post_repository.dart';

/// Quản lý danh sách bài đăng trên trang cá nhân của một người dùng.
/// Người khác chỉ thấy bài công khai; chủ trang thấy tất cả bài của mình.
class PublicProfileViewModel extends ChangeNotifier {
  PublicProfileViewModel(
    this._repository, {
    required this.profileUid,
    required this.isMine,
  });

  static const _pageSize = 12;
  static const _genericError = 'Không thể tải bài đăng, vui lòng thử lại';

  final PostRepository _repository;
  final String profileUid;
  final bool isMine;

  final List<PostModel> _posts = [];
  Object? _lastDoc;
  bool _disposed = false;

  /// Tăng mỗi lần tải lại từ đầu. Kết quả "tải thêm" của lượt cũ sẽ bị bỏ qua,
  /// tránh việc bài của lượt cũ chen vào danh sách mới.
  int _generation = 0;

  /// Đang tải trang đầu (hoặc đang làm mới).
  bool isLoading = false;

  /// Đang tải thêm trang kế tiếp khi cuộn xuống.
  bool isLoadingMore = false;

  bool hasMore = true;

  /// Tải thêm bị lỗi: dừng tự động thử lại, chờ người dùng bấm "Thử lại".
  bool loadMoreFailed = false;

  String? errorMessage;

  UnmodifiableListView<PostModel> get posts => UnmodifiableListView(_posts);

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // ---------- Tải danh sách ----------

  /// Tải (hoặc tải lại) từ trang đầu. Dùng cho lần mở màn hình và kéo để làm mới.
  Future<void> loadFirstPage() async {
    if (isLoading) return;

    final generation = ++_generation;
    isLoading = true;
    isLoadingMore = false;
    loadMoreFailed = false;
    errorMessage = null;
    notifyListeners();

    try {
      final page = await _fetchPage(startAfter: null);
      if (generation != _generation) return;

      _posts
        ..clear()
        ..addAll(page.posts);
      _lastDoc = page.lastDoc;
      hasMore = page.hasMore;
    } on PostException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = _genericError;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refresh() => loadFirstPage();

  /// Tải trang kế tiếp. Gọi mỗi khi người dùng cuộn gần cuối danh sách.
  Future<void> loadMore() async {
    if (!hasMore || isLoading || isLoadingMore || loadMoreFailed) return;

    final generation = _generation;
    isLoadingMore = true;
    notifyListeners();

    try {
      final page = await _fetchPage(startAfter: _lastDoc);
      if (generation != _generation) return;

      // Loại bài đã có (phòng trường hợp dữ liệu thay đổi giữa hai lần tải)
      final existingIds = _posts.map((p) => p.id).toSet();
      _posts.addAll(page.posts.where((p) => !existingIds.contains(p.id)));
      _lastDoc = page.lastDoc;
      hasMore = page.hasMore;
    } catch (_) {
      if (generation == _generation) loadMoreFailed = true;
    } finally {
      if (generation == _generation) {
        isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  /// Người dùng bấm "Thử lại" sau khi tải thêm bị lỗi.
  Future<void> retryLoadMore() {
    loadMoreFailed = false;
    return loadMore();
  }

  Future<PostPage> _fetchPage({required Object? startAfter}) {
    return _repository.fetchUserPosts(
      profileUid,
      isMine: isMine,
      startAfter: startAfter,
      limit: _pageSize,
    );
  }

  // ---------- Thao tác trên từng bài ----------

  /// Cập nhật giao diện ngay, rồi gửi lên server; lỗi thì hoàn lại.
  /// Trả về null nếu thành công, hoặc thông báo lỗi để màn hình hiển thị.
  Future<String?> toggleReaction(PostModel post, ReactionType tapped) async {
    final index = _posts.indexWhere((p) => p.id == post.id);
    if (index < 0) return null;

    final oldPost = _posts[index];
    final newReaction = oldPost.myReaction == tapped ? null : tapped;

    _posts[index] = oldPost.withReaction(newReaction);
    notifyListeners();

    try {
      await _repository.toggleReaction(post.id, newReaction);
      return null;
    } on PostException catch (e) {
      _restorePost(oldPost);
      return e.message;
    } catch (_) {
      _restorePost(oldPost);
      return 'Không thể gửi cảm xúc, vui lòng thử lại';
    }
  }

  /// Tải lại một bài (ví dụ để cập nhật số bình luận sau khi quay về từ màn bình luận).
  Future<void> reloadPost(String postId) async {
    try {
      final fresh = await _repository.fetchPost(postId);
      final index = _posts.indexWhere((p) => p.id == postId);
      if (index < 0) return;

      _posts[index] = fresh;
      notifyListeners();
    } catch (_) {
      // Không tải lại được thì giữ nguyên dữ liệu đang hiển thị
    }
  }

  void _restorePost(PostModel oldPost) {
    final index = _posts.indexWhere((p) => p.id == oldPost.id);
    if (index < 0) return;

    _posts[index] = oldPost;
    notifyListeners();
  }
}
