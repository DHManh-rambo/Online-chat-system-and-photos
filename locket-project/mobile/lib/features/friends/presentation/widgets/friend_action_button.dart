import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/repositories/friend_repository.dart';
import '../viewmodels/friend_action_viewmodel.dart';

/// Nút hành động kết bạn, đổi theo quan hệ hiện tại.
/// Truyền vào tham số `action` của PublicProfileScreen.
class FriendActionButton extends StatefulWidget {
  final FriendRepository repository;
  final String myUid;
  final String otherUid;

  const FriendActionButton({
    super.key,
    required this.repository,
    required this.myUid,
    required this.otherUid,
  });

  @override
  State<FriendActionButton> createState() => _FriendActionButtonState();
}

class _FriendActionButtonState extends State<FriendActionButton> {
  late final FriendActionViewModel _viewModel = FriendActionViewModel(
    widget.repository,
    myUid: widget.myUid,
    otherUid: widget.otherUid,
  );

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  /// Chạy một hành động rồi hiện thông báo kết quả.
  Future<void> _perform(Future<String> Function() action) async {
    final message = await action();
    if (!mounted || message.isEmpty) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmUnfriend() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hủy kết bạn?'),
        content: const Text(
          'Hai bạn vẫn nhắn tin được nếu đã có cuộc trò chuyện, '
          'nhưng sẽ không còn xem được bài đăng chế độ "Bạn bè" của nhau.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Giữ lại'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hủy kết bạn'),
          ),
        ],
      ),
    );

    if (confirmed == true) _perform(_viewModel.unfriend);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _viewModel,
      builder: (context, _) {
        if (!_viewModel.isReady) return const _LoadingButton();

        final isBusy = _viewModel.isBusy;

        switch (_viewModel.relation) {
          case FriendRelation.blockedByMe:
            return FilledButton.icon(
              style: _unblockStyle,
              onPressed: isBusy ? null : () => _perform(_viewModel.unblock),
              icon: const Icon(Icons.lock_open_rounded),
              label: const Text('Bỏ chặn'),
            );

          case FriendRelation.none:
            return FilledButton.icon(
              style: _filledStyle,
              onPressed: isBusy ? null : () => _perform(_viewModel.sendRequest),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Kết bạn'),
            );

          case FriendRelation.requestSent:
            return OutlinedButton.icon(
              style: _outlinedStyle,
              onPressed: isBusy
                  ? null
                  : () => _perform(_viewModel.cancelRequest),
              icon: const Icon(Icons.hourglass_top_rounded),
              label: const Text('Hủy lời mời'),
            );

          case FriendRelation.requestReceived:
            return Row(
              children: [
                Expanded(
                  child: FilledButton(
                    style: _filledStyle,
                    onPressed: isBusy
                        ? null
                        : () => _perform(_viewModel.acceptRequest),
                    child: const Text('Chấp nhận'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    style: _outlinedStyle,
                    onPressed: isBusy
                        ? null
                        : () => _perform(_viewModel.declineRequest),
                    child: const Text('Từ chối'),
                  ),
                ),
              ],
            );

          case FriendRelation.friends:
            return OutlinedButton.icon(
              style: _outlinedStyle,
              onPressed: isBusy ? null : _confirmUnfriend,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Bạn bè'),
            );
        }
      },
    );
  }

  static final _filledStyle = FilledButton.styleFrom(
    backgroundColor: AppColors.appleBlue,
    minimumSize: const Size.fromHeight(46),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );

  static final _outlinedStyle = OutlinedButton.styleFrom(
    foregroundColor: AppColors.appleBlue,
    side: const BorderSide(color: AppColors.lightBorder),
    minimumSize: const Size.fromHeight(46),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );

  // Màu đỏ để không nhầm với nút Kết bạn (xanh)
  static final _unblockStyle = FilledButton.styleFrom(
    backgroundColor: Colors.red.shade600,
    minimumSize: const Size.fromHeight(46),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );
}

/// Giữ chỗ cho nút trong lúc chờ dữ liệu đầu tiên, để bố cục không bị giật.
class _LoadingButton extends StatelessWidget {
  const _LoadingButton();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 46,
      child: Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}
