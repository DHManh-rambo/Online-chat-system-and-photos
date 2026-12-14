import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/models/public_profile.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../domain/repositories/friend_repository.dart';
import '../viewmodels/blocked_users_viewmodel.dart';

/// Danh sách những người mình đã chặn, kèm nút Bỏ chặn.
class BlockedUsersScreen extends StatefulWidget {
  final FriendRepository friendRepository;
  final ProfileRepository profileRepository;
  final String myUid;

  const BlockedUsersScreen({
    super.key,
    required this.friendRepository,
    required this.profileRepository,
    required this.myUid,
  });

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  late final BlockedUsersViewModel _viewModel = BlockedUsersViewModel(
    widget.friendRepository,
    widget.profileRepository,
    myUid: widget.myUid,
  );

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _unblock(PublicProfile profile) async {
    final message = await _viewModel.unblock(profile);
    if (!mounted || message.isEmpty) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pearlWhite,
      appBar: AppBar(title: const Text('Người đã chặn')),
      body: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) => _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (!_viewModel.isLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    final blockedUsers = _viewModel.blockedUsers;
    if (blockedUsers.isEmpty) {
      return _MessageView(text: _viewModel.errorMessage ?? 'Bạn chưa chặn ai');
    }

    return ListView.separated(
      itemCount: blockedUsers.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final profile = blockedUsers[index];
        final isBusy = _viewModel.busyUids.contains(profile.uid);

        return _BlockedUserTile(
          profile: profile,
          onUnblock: isBusy ? null : () => _unblock(profile),
        );
      },
    );
  }
}

/// Một dòng: ảnh đại diện + tên + nút Bỏ chặn.
class _BlockedUserTile extends StatelessWidget {
  final PublicProfile profile;
  final VoidCallback? onUnblock;

  const _BlockedUserTile({required this.profile, required this.onUnblock});

  @override
  Widget build(BuildContext context) {
    final avatarUrl = profile.avatarUrl;
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
      trailing: OutlinedButton(
        onPressed: onUnblock,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.appleBlue,
          side: const BorderSide(color: AppColors.lightBorder),
        ),
        child: const Text('Bỏ chặn'),
      ),
    );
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
