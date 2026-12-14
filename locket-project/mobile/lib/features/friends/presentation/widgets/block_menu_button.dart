import 'package:flutter/material.dart';

import '../../../../core/errors/friend_exception.dart';
import '../../../../shared/models/public_profile.dart';
import '../../domain/repositories/friend_repository.dart';

/// Menu ba chấm trên trang cá nhân, hiện một mục: "Chặn người dùng".
/// Truyền vào `PublicProfileScreen(appBarActions: [...])`.
///
/// Chặn thành công thì trang ở lại: nút hành động tự đổi thành "Bỏ chặn"
/// và menu này tự ẩn (vì đã chặn rồi).
class BlockMenuButton extends StatefulWidget {
  final FriendRepository repository;
  final String myUid;
  final PublicProfile profile;

  const BlockMenuButton({
    super.key,
    required this.repository,
    required this.myUid,
    required this.profile,
  });

  @override
  State<BlockMenuButton> createState() => _BlockMenuButtonState();
}

class _BlockMenuButtonState extends State<BlockMenuButton> {
  late final Stream<bool> _isBlockedByMe = widget.repository.watchIsBlockedByMe(
    widget.myUid,
    widget.profile.uid,
  );

  bool _isBusy = false;

  Future<void> _confirmAndBlock() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Chặn ${widget.profile.fullName}?'),
        content: const Text(
          'Hai bạn sẽ không còn là bạn bè, không tìm thấy và không gửi được '
          'lời mời cho nhau. Họ sẽ không được thông báo là bạn đã chặn.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Chặn'),
          ),
        ],
      ),
    );

    if (confirmed == true) await _block();
  }

  Future<void> _block() async {
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _isBusy = true);
    try {
      await widget.repository.blockUser(widget.profile.uid);
      messenger.showSnackBar(
        SnackBar(content: Text('Đã chặn ${widget.profile.fullName}')),
      );
    } on FriendException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Đã có lỗi xảy ra, vui lòng thử lại')),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: _isBlockedByMe,
      builder: (context, snapshot) {
        // Đã chặn rồi thì ẩn menu: nút "Bỏ chặn" đã nằm ở phần đầu trang
        if (snapshot.data ?? false) return const SizedBox.shrink();

        return PopupMenuButton<String>(
          enabled: !_isBusy,
          icon: const Icon(Icons.more_horiz_rounded),
          onSelected: (_) => _confirmAndBlock(),
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'block', child: Text('Chặn người dùng')),
          ],
        );
      },
    );
  }
}
