import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../shared/models/public_profile.dart';
import '../../../domain/entities/message_model.dart';
import '../../../domain/repositories/chat_repository.dart';
import '../utils/chat_time_formatter.dart';
import '../viewmodels/chat_list_viewmodel.dart';
import '../viewmodels/chat_room_viewmodel.dart';
import '../widgets/chat_avatar.dart';
import '../widgets/message_bubble.dart';
import '../widgets/message_input_bar.dart';

/// Phòng chat: danh sách tin nhắn (mới nhất ở dưới) và ô nhập tin.
class ChatRoomScreen extends StatefulWidget {
  final ChatRepository chatRepository;
  final String chatId;

  /// Người đang dùng app (chính mình).
  final String myUid;

  /// Người còn lại trong chat. null nếu không còn hồ sơ (tài khoản đã xóa).
  final PublicProfile? otherProfile;

  const ChatRoomScreen({
    super.key,
    required this.chatRepository,
    required this.chatId,
    required this.myUid,
    required this.otherProfile,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  /// Khoảng cách tới tin cũ nhất đang có thì bắt đầu tải trang cũ hơn.
  static const _loadOlderThreshold = 300.0;

  late final ChatRoomViewModel _viewModel = ChatRoomViewModel(
    widget.chatRepository,
    chatId: widget.chatId,
    myUid: widget.myUid,
  );
  final _scrollController = ScrollController();

  String get _otherName =>
      widget.otherProfile?.fullName ?? ChatListEntry.unavailableAccountName;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  // ---------- Hành động ----------

  /// Danh sách đảo ngược (reverse) nên đầu trên cùng là tin CŨ nhất.
  /// Cuộn gần tới đó thì tải thêm tin cũ.
  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;
    if (position.pixels > position.maxScrollExtent - _loadOlderThreshold) {
      _viewModel.loadOlder();
    }
  }

  void _scrollToLatest() {
    if (!_scrollController.hasClients) return;

    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  /// Trả về lỗi (nếu có) để ô nhập biết đường trả lại nội dung.
  Future<String?> _sendText(String text) async {
    _scrollToLatest();

    final errorMessage = await _viewModel.sendText(text);
    if (errorMessage != null && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorMessage)));
    }
    return errorMessage;
  }

  // ---------- Giao diện ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pearlWhite,
      appBar: AppBar(centerTitle: false, title: _buildTitle()),
      body: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) {
          return Column(
            children: [
              Expanded(child: _buildMessages()),
              MessageInputBar(
                onSend: _sendText,
                lockedMessage: _viewModel.sendingLockedMessage,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTitle() {
    return Row(
      children: [
        ChatAvatar(profile: widget.otherProfile, radius: 16),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _otherName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildMessages() {
    if (!_viewModel.isLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    final messages = _viewModel.messages;
    if (messages.isEmpty) {
      return _MessageView(
        text: _viewModel.errorMessage ?? 'Hãy gửi lời chào đầu tiên',
      );
    }

    final showOlderFooter =
        _viewModel.isLoadingOlder || _viewModel.loadOlderFailed;

    return ListView.builder(
      controller: _scrollController,
      reverse: true, // tin mới nhất (index 0) nằm dưới cùng
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: messages.length + (showOlderFooter ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= messages.length) return _buildOlderFooter();
        return _buildMessageItem(messages, index);
      },
    );
  }

  Widget _buildMessageItem(List<MessageModel> messages, int index) {
    final message = messages[index];
    // Danh sách mới nhất trước nên tin kề trước đó về mặt thời gian nằm ở index + 1
    final olderMessage = index + 1 < messages.length
        ? messages[index + 1]
        : null;

    final sentAt = message.createdAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sentAt != null && _shouldShowDayHeader(sentAt, olderMessage))
          _DayHeader(text: ChatTimeFormatter.dayHeader(sentAt)),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: MessageBubble(
            message: message,
            isMine: message.isSentBy(widget.myUid),
          ),
        ),
      ],
    );
  }

  /// Hiện tiêu đề ngày phía trên tin đầu tiên của mỗi ngày.
  bool _shouldShowDayHeader(DateTime sentAt, MessageModel? olderMessage) {
    if (olderMessage == null) {
      // Đây là tin cũ nhất đang có. Còn tin cũ hơn chưa tải thì chưa biết có đầu ngày không
      return !_viewModel.hasMoreOlder;
    }

    final olderSentAt = olderMessage.createdAt;
    if (olderSentAt == null) return false;

    return !ChatTimeFormatter.isSameDay(sentAt, olderSentAt);
  }

  Widget _buildOlderFooter() {
    if (_viewModel.isLoadingOlder) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Center(
      child: TextButton(
        onPressed: _viewModel.retryLoadOlder,
        child: const Text('Không tải thêm được. Thử lại'),
      ),
    );
  }
}

/// Dòng ngăn cách giữa các ngày: "Hôm nay", "Hôm qua", "05/12/2026".
class _DayHeader extends StatelessWidget {
  final String text;

  const _DayHeader({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Text(
          text,
          style: const TextStyle(fontSize: 12, color: AppColors.softGray),
        ),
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
          style: const TextStyle(color: AppColors.softGray),
        ),
      ),
    );
  }
}
