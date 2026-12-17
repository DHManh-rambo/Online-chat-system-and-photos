import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/models/public_profile.dart';
import '../../../../shared/models/user_model.dart';
import '../../../post/domain/repositories/post_repository.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../search/domain/repositories/search_repository.dart';
import '../../../search/presentation/screens/search_screen.dart';
import '../../domain/repositories/friend_repository.dart';
import '../viewmodels/friends_viewmodel.dart';
import 'friend_profile_screen.dart';

/// Tab "Bạn bè": ô tìm kiếm + 3 danh sách (Bạn bè, Lời mời nhận, Đã gửi).
///
/// Hủy kết bạn thực hiện ở trang cá nhân của người đó (nút "Bạn bè"),
/// nên danh sách ở đây chỉ cần bấm vào một dòng để mở trang.
class FriendsScreen extends StatefulWidget {
  final UserModel user;
  final SearchRepository searchRepository;
  final PostRepository postRepository;
  final FriendRepository friendRepository;
  final ProfileRepository profileRepository;
  final ChatRepository chatRepository;

  const FriendsScreen({
    super.key,
    required this.user,
    required this.searchRepository,
    required this.postRepository,
    required this.friendRepository,
    required this.profileRepository,
    required this.chatRepository,
  });

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  /// Chừa chỗ cho thanh điều hướng nổi ở đáy (giống ProfileScreen).
  static const _listBottomPadding = 130.0;

  late final FriendsViewModel _viewModel = FriendsViewModel(
    widget.friendRepository,
    widget.profileRepository,
    myUid: widget.user.uid,
  );

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  // ---------- Điều hướng ----------

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchScreen(
          repository: widget.searchRepository,
          onSelected: _openProfile,
        ),
      ),
    );
  }

  /// Dùng chung cho kết quả tìm kiếm và các danh sách bên dưới.
  /// FriendProfileScreen tự kiểm tra chặn và ghép nút Kết bạn / menu Chặn.
  void _openProfile(PublicProfile profile) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FriendProfileScreen(
          profile: profile,
          viewer: widget.user,
          postRepository: widget.postRepository,
          friendRepository: widget.friendRepository,
          chatRepository: widget.chatRepository,
        ),
      ),
    );
  }

  /// Chạy một hành động rồi hiện thông báo kết quả.
  Future<void> _perform(Future<String> action) async {
    final message = await action;
    if (!mounted || message.isEmpty) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------- Giao diện ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pearlWhite,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bạn bè',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              _buildSearchBox(),
              const SizedBox(height: 8),
              Expanded(
                child: AnimatedBuilder(
                  animation: _viewModel,
                  builder: (context, _) => _buildTabs(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBox() {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _openSearch,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(Icons.search_rounded, color: Colors.grey.shade600),
              const SizedBox(width: 12),
              Text(
                'Tìm theo tên hoặc email',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabs() {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          TabBar(
            labelColor: AppColors.appleBlue,
            indicatorColor: AppColors.appleBlue,
            dividerColor: Colors.transparent,
            tabs: [
              const Tab(text: 'Bạn bè'),
              Tab(text: _tabLabel('Lời mời', _viewModel.incoming.length)),
              Tab(text: _tabLabel('Đã gửi', _viewModel.outgoing.length)),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildFriendsTab(),
                _buildIncomingTab(),
                _buildOutgoingTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Hiện số lượng bên cạnh tên tab khi có dữ liệu, ví dụ "Lời mời (2)".
  String _tabLabel(String text, int count) {
    return count == 0 ? text : '$text ($count)';
  }

  // ---------- Từng tab ----------

  Widget _buildFriendsTab() {
    if (!_viewModel.isFriendsLoaded) return const _LoadingView();

    final friends = _viewModel.friends;
    if (friends.isEmpty) {
      return _MessageView(
        text: _viewModel.errorMessage ?? 'Bạn chưa có người bạn nào',
      );
    }

    return _buildList(
      itemCount: friends.length,
      itemBuilder: (index) {
        final profile = friends[index];
        return _PersonTile(
          profile: profile,
          onTap: () => _openProfile(profile),
          trailing: const Icon(Icons.chevron_right_rounded),
        );
      },
    );
  }

  Widget _buildIncomingTab() {
    if (!_viewModel.isIncomingLoaded) return const _LoadingView();

    final entries = _viewModel.incoming;
    if (entries.isEmpty) {
      return _MessageView(
        text: _viewModel.errorMessage ?? 'Không có lời mời nào',
      );
    }

    return _buildList(
      itemCount: entries.length,
      itemBuilder: (index) {
        final entry = entries[index];
        final isBusy = _viewModel.busyRequestIds.contains(entry.request.id);

        return _PersonTile(
          profile: entry.profile,
          onTap: () => _openProfile(entry.profile),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Từ chối',
                icon: const Icon(Icons.close_rounded),
                onPressed: isBusy
                    ? null
                    : () => _perform(_viewModel.declineRequest(entry)),
              ),
              IconButton(
                tooltip: 'Chấp nhận',
                color: AppColors.appleBlue,
                icon: const Icon(Icons.check_rounded),
                onPressed: isBusy
                    ? null
                    : () => _perform(_viewModel.acceptRequest(entry)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOutgoingTab() {
    if (!_viewModel.isOutgoingLoaded) return const _LoadingView();

    final entries = _viewModel.outgoing;
    if (entries.isEmpty) {
      return _MessageView(
        text: _viewModel.errorMessage ?? 'Bạn chưa gửi lời mời nào',
      );
    }

    return _buildList(
      itemCount: entries.length,
      itemBuilder: (index) {
        final entry = entries[index];
        final isBusy = _viewModel.busyRequestIds.contains(entry.request.id);

        return _PersonTile(
          profile: entry.profile,
          onTap: () => _openProfile(entry.profile),
          trailing: TextButton(
            onPressed: isBusy
                ? null
                : () => _perform(_viewModel.cancelRequest(entry)),
            child: const Text('Hủy lời mời'),
          ),
        );
      },
    );
  }

  Widget _buildList({
    required int itemCount,
    required Widget Function(int index) itemBuilder,
  }) {
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: _listBottomPadding),
      itemCount: itemCount,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) => itemBuilder(index),
    );
  }
}

/// Một dòng: ảnh đại diện + tên + phần bên phải (nút hoặc mũi tên).
class _PersonTile extends StatelessWidget {
  final PublicProfile profile;
  final VoidCallback onTap;
  final Widget trailing;

  const _PersonTile({
    required this.profile,
    required this.onTap,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final avatarUrl = profile.avatarUrl;
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      leading: CircleAvatar(
        radius: 24,
        backgroundImage: hasAvatar
            ? CachedNetworkImageProvider(avatarUrl)
            : null,
        child: hasAvatar ? null : Text(profile.initials),
      ),
      title: Text(
        profile.fullName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      trailing: trailing,
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

class _MessageView extends StatelessWidget {
  final String text;

  const _MessageView({required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade500),
        ),
      ),
    );
  }
}
