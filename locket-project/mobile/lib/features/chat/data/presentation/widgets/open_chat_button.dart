import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../shared/models/public_profile.dart';
import '../../../domain/repositories/chat_repository.dart';
import '../screens/chat_room_screen.dart';
import '../viewmodels/open_chat_viewmodel.dart';

/// Nút "Nhắn tin" trên trang cá nhân: tạo hoặc lấy chat direct rồi mở phòng chat.
/// Nếu chưa là bạn hoặc đang bị chặn thì backend từ chối và nút hiện thông báo lỗi.
class OpenChatButton extends StatefulWidget {
  final ChatRepository chatRepository;
  final String myUid;

  /// Người muốn nhắn tin.
  final PublicProfile profile;

  const OpenChatButton({
    super.key,
    required this.chatRepository,
    required this.myUid,
    required this.profile,
  });

  @override
  State<OpenChatButton> createState() => _OpenChatButtonState();
}

class _OpenChatButtonState extends State<OpenChatButton> {
  late final OpenChatViewModel _viewModel = OpenChatViewModel(
    widget.chatRepository,
    otherUid: widget.profile.uid,
  );

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _openChat() async {
    final chatId = await _viewModel.openDirectChat();
    if (!mounted) return;

    if (chatId == null) {
      final errorMessage = _viewModel.errorMessage;
      if (errorMessage != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorMessage)));
      }
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          chatRepository: widget.chatRepository,
          chatId: chatId,
          myUid: widget.myUid,
          otherProfile: widget.profile,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _viewModel,
      builder: (context, _) {
        return OutlinedButton.icon(
          style: _buttonStyle,
          onPressed: _viewModel.isBusy ? null : _openChat,
          icon: const Icon(Icons.chat_bubble_outline_rounded),
          label: const Text('Nhắn tin'),
        );
      },
    );
  }

  static final _buttonStyle = OutlinedButton.styleFrom(
    foregroundColor: AppColors.appleBlue,
    side: const BorderSide(color: AppColors.lightBorder),
    minimumSize: const Size.fromHeight(46),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );
}
