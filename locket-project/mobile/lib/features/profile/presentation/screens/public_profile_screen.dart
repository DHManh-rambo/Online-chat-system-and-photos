import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/models/public_profile.dart';
import '../../../../shared/models/user_model.dart';
import '../../../post/domain/entities/post_model.dart';
import '../../../post/domain/repositories/post_repository.dart';
import '../../../post/presentation/screens/comment_screen.dart';
import '../../../post/presentation/widgets/post_card.dart';
import '../viewmodels/public_profile_viewmodel.dart';

/// Trang cá nhân của một người dùng: ảnh, tên và các bài đăng công khai.
/// Không có email, SĐT, ngày sinh vì [PublicProfile] không chứa các trường đó.
class PublicProfileScreen extends StatefulWidget {
  /// Người được xem.
  final PublicProfile profile;

  /// Người đang xem (chính mình), dùng cho phần bình luận và để biết có phải trang của mình.
  final UserModel viewer;

  final PostRepository postRepository;

  /// Khu vực nút hành động (Kết bạn, Nhắn tin...).
  /// Bước kết bạn sẽ truyền widget vào đây.
  final Widget? action;

  /// Các nút trên thanh tiêu đề (vd: menu Chặn).
  final List<Widget>? appBarActions;

  const PublicProfileScreen({
    super.key,
    required this.profile,
    required this.viewer,
    required this.postRepository,
    this.action,
    this.appBarActions,
  });

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  /// Khoảng cách tới cuối danh sách thì bắt đầu tải trang kế tiếp.
  static const _loadMoreThreshold = 400.0;

  late final bool _isMine = widget.profile.uid == widget.viewer.uid;
  late final PublicProfileViewModel _viewModel = PublicProfileViewModel(
    widget.postRepository,
    profileUid: widget.profile.uid,
    isMine: _isMine,
  );
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _viewModel.loadFirstPage();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;

    final position = _scroll.position;
    if (position.pixels > position.maxScrollExtent - _loadMoreThreshold) {
      _viewModel.loadMore();
    }
  }

  // ---------- Hành động trên bài đăng ----------

  Future<void> _onReact(PostModel post, ReactionType tapped) async {
    final error = await _viewModel.toggleReaction(post, tapped);
    if (error != null && mounted) _showMessage(error);
  }

  Future<void> _openComments(PostModel post) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CommentScreen(
          post: post,
          repository: widget.postRepository,
          currentUserName: widget.viewer.fullName,
        ),
      ),
    );
    // Quay về thì cập nhật lại số bình luận của bài vừa xem
    _viewModel.reloadPost(post.id);
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // ---------- Giao diện ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pearlWhite,
      appBar: AppBar(actions: widget.appBarActions),
      body: RefreshIndicator(
        color: AppColors.appleBlue,
        onRefresh: _viewModel.refresh,
        child: AnimatedBuilder(
          animation: _viewModel,
          builder: (context, _) {
            return CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: _ProfileHeader(
                    profile: widget.profile,
                    postsTitle: _isMine ? 'Bài đăng' : 'Bài đăng công khai',
                    action: widget.action,
                  ),
                ),
                ..._buildPostSlivers(context),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildPostSlivers(BuildContext context) {
    final posts = _viewModel.posts;

    // Chưa có bài nào: đang tải, lỗi hoặc thật sự rỗng
    if (posts.isEmpty) {
      return [
        SliverFillRemaining(hasScrollBody: false, child: _buildEmptyContent()),
      ];
    }

    final showFooter = _viewModel.isLoadingMore || _viewModel.loadMoreFailed;
    final bottomPadding = 24 + MediaQuery.paddingOf(context).bottom;

    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPadding),
        sliver: SliverList.separated(
          itemCount: posts.length + (showFooter ? 1 : 0),
          separatorBuilder: (context, index) => const SizedBox(height: 16),
          itemBuilder: (context, index) {
            if (index >= posts.length) return _buildListFooter();

            final post = posts[index];
            return PostCard(
              post: post,
              name: widget.profile.fullName,
              avatarUrl: widget.profile.avatarUrl,
              onReact: (reaction) => _onReact(post, reaction),
              onComment: () => _openComments(post),
            );
          },
        ),
      ),
    ];
  }

  Widget _buildEmptyContent() {
    if (_viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final error = _viewModel.errorMessage;
    if (error != null) {
      return _MessageView(
        icon: Icons.cloud_off_rounded,
        text: error,
        actionLabel: 'Thử lại',
        onAction: _viewModel.refresh,
      );
    }

    return _MessageView(
      icon: Icons.photo_library_outlined,
      text: _isMine
          ? 'Bạn chưa có bài đăng nào'
          : 'Chưa có bài đăng công khai nào',
    );
  }

  Widget _buildListFooter() {
    if (_viewModel.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Center(
      child: TextButton(
        onPressed: _viewModel.retryLoadMore,
        child: const Text('Không tải thêm được. Thử lại'),
      ),
    );
  }
}

/// Phần đầu trang: ảnh đại diện, tên, nút hành động và tiêu đề danh sách bài.
class _ProfileHeader extends StatelessWidget {
  final PublicProfile profile;
  final String postsTitle;
  final Widget? action;

  const _ProfileHeader({
    required this.profile,
    required this.postsTitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final avatarUrl = profile.avatarUrl;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        children: [
          CircleAvatar(
            radius: 52,
            backgroundColor: AppColors.iceBlue,
            backgroundImage: (avatarUrl == null || avatarUrl.isEmpty)
                ? null
                : CachedNetworkImageProvider(avatarUrl),
            child: (avatarUrl == null || avatarUrl.isEmpty)
                ? Text(
                    profile.initials,
                    style: const TextStyle(
                      fontSize: 38,
                      color: AppColors.appleBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 16),
          Text(
            profile.fullName,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              postsTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thông báo giữa màn hình (rỗng hoặc lỗi), có thể kèm nút hành động.
class _MessageView extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _MessageView({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: AppColors.softGray),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.softGray),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
