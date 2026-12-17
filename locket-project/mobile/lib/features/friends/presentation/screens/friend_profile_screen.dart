import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/models/public_profile.dart';
import '../../../../shared/models/user_model.dart';
import '../../../post/domain/repositories/post_repository.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../../../chat/data/presentation/widgets/open_chat_button.dart';
import '../../../profile/presentation/screens/public_profile_screen.dart';
import '../../domain/repositories/friend_repository.dart';
import '../viewmodels/profile_availability_viewmodel.dart';
import '../widgets/block_menu_button.dart';
import '../widgets/friend_action_button.dart';

/// Cửa vào trang cá nhân của một người từ phía tính năng bạn bè.
///
/// 1. Kiểm tra có được xem không (người kia đã chặn mình thì không).
/// 2. Nếu được: mở PublicProfileScreen kèm nút Kết bạn / Bỏ chặn và menu Chặn.
///    Màn PublicProfileScreen không cần biết gì về bạn bè hay chặn.
class FriendProfileScreen extends StatefulWidget {
  final PublicProfile profile;

  /// Người đang xem (chính mình).
  final UserModel viewer;

  final PostRepository postRepository;
  final FriendRepository friendRepository;
  final ChatRepository chatRepository;

  const FriendProfileScreen({
    super.key,
    required this.profile,
    required this.viewer,
    required this.postRepository,
    required this.friendRepository,
    required this.chatRepository,
  });

  @override
  State<FriendProfileScreen> createState() => _FriendProfileScreenState();
}

class _FriendProfileScreenState extends State<FriendProfileScreen> {
  late final bool _isMine = widget.profile.uid == widget.viewer.uid;
  // Dùng để ẩn nút Nhắn tin khi mình đã chặn người này
  late final Stream<bool> _isBlockedByMe = widget.friendRepository
      .watchIsBlockedByMe(widget.viewer.uid, widget.profile.uid);

  late final ProfileAvailabilityViewModel _viewModel =
      ProfileAvailabilityViewModel(
        widget.friendRepository,
        myUid: widget.viewer.uid,
        otherUid: widget.profile.uid,
      );

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _viewModel,
      builder: (context, _) {
        switch (_viewModel.availability) {
          case ProfileAvailability.loading:
            return const _StatusScaffold(child: CircularProgressIndicator());

          case ProfileAvailability.unavailable:
            return const _StatusScaffold(
              child: _StatusMessage(
                icon: Icons.person_off_outlined,
                text: 'Không tìm thấy tài khoản',
              ),
            );

          case ProfileAvailability.failed:
            return _StatusScaffold(
              child: _StatusMessage(
                icon: Icons.cloud_off_rounded,
                text: 'Không tải được trang cá nhân',
                actionLabel: 'Thử lại',
                onAction: _viewModel.load,
              ),
            );

          case ProfileAvailability.available:
            return _buildProfile();
        }
      },
    );
  }

  Widget _buildProfile() {
    return PublicProfileScreen(
      profile: widget.profile,
      viewer: widget.viewer,
      postRepository: widget.postRepository,
      // Trang của chính mình thì không có nút kết bạn và không có menu chặn
      action: _isMine ? null : _buildActions(),
      appBarActions: _isMine
          ? null
          : [
              BlockMenuButton(
                repository: widget.friendRepository,
                myUid: widget.viewer.uid,
                profile: widget.profile,
              ),
            ],
    );
  }

  /// Nút Kết bạn / Bỏ chặn và nút Nhắn tin xếp dọc.
  Widget _buildActions() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FriendActionButton(
          repository: widget.friendRepository,
          myUid: widget.viewer.uid,
          otherUid: widget.profile.uid,
        ),
        StreamBuilder<bool>(
          stream: _isBlockedByMe,
          builder: (context, snapshot) {
            // Đã chặn thì không hiện nút Nhắn tin (nút Bỏ chặn đã nằm ở trên)
            if (snapshot.data ?? false) return const SizedBox.shrink();

            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: OpenChatButton(
                chatRepository: widget.chatRepository,
                myUid: widget.viewer.uid,
                profile: widget.profile,
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Khung trống có nút quay lại, dùng cho các trạng thái chưa có trang để hiện.
class _StatusScaffold extends StatelessWidget {
  final Widget child;

  const _StatusScaffold({required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pearlWhite,
      appBar: AppBar(),
      body: Center(child: child),
    );
  }
}

class _StatusMessage extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _StatusMessage({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
