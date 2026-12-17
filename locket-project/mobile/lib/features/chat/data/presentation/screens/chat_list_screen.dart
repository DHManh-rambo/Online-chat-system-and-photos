import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../shared/models/public_profile.dart';
import '../../../../../shared/models/user_model.dart';
import '../../../../friends/domain/repositories/friend_repository.dart';
import '../../../../profile/domain/repositories/profile_repository.dart';
import '../../../../search/domain/repositories/search_repository.dart';
import '../../../../search/presentation/screens/search_screen.dart';
import '../../../domain/repositories/chat_repository.dart';
import '../utils/chat_time_formatter.dart';
import '../viewmodels/chat_list_viewmodel.dart';
import '../widgets/chat_avatar.dart';
import 'chat_room_screen.dart';

/// Tab "Chat": ô tìm người để nhắn + danh sách cuộc trò chuyện
/// (kèm bạn bè chưa nhắn lần nào ở phía dưới).
class ChatListScreen extends StatefulWidget {
  final UserModel user;
  final ChatRepository chatRepository;
  final FriendRepository friendRepository;
  final ProfileRepository profileRepository;
  final SearchRepository searchRepository;

  const ChatListScreen({
    super.key,
    required this.user,
    required this.chatRepository,
    required this.friendRepository,
    required this.profileRepository,
    required this.searchRepository,
  });

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  /// Chừa chỗ cho thanh điều hướng nổi ở đáy (giống FriendsScreen).
  static const _listBottomPadding = 130.0;

  late final ChatListViewModel _viewModel = ChatListViewModel(
    widget.chatRepository,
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
          onSelected: _openChatWithProfile,
        ),
      ),
    );
  }

  void _openChatRoom({
    required String chatId,
    required PublicProfile? otherProfile,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          chatRepository: widget.chatRepository,
          chatId: chatId,
          myUid: widget.user.uid,
          otherProfile: otherProfile,
        ),
      ),
    );
  }

  /// Bấm một dòng: đã có cuộc trò chuyện thì mở thẳng,
  /// bạn bè chưa nhắn lần nào thì tạo chat rồi mới mở.
  void _onEntryTap(ChatListEntry entry) {
    final chat = entry.chat;
    if (chat != null) {
      _openChatRoom(chatId: chat.id, otherProfile: entry.otherProfile);
      return;
    }

    final profile = entry.otherProfile;
    if (profile != null) _openChatWithProfile(profile);
  }

  /// Dùng chung cho kết quả tìm kiếm và bạn bè chưa nhắn lần nào.
  /// Chưa có chat thì backend tạo; đang bị chặn thì backend từ chối.
  Future<void> _openChatWithProfile(PublicProfile profile) async {
    if (profile.uid == widget.user.uid) {
      _showMessage('Bạn không thể nhắn tin cho chính mình');
      return;
    }

    final result = await _viewModel.openChat(profile.uid);
    if (!mounted) return;

    final errorMessage = result.errorMessage;
    if (errorMessage != null) {
      _showMessage(errorMessage);
      return;
    }

    final chatId = result.chatId;
    if (chatId == null) return; // lần mở trước chưa xong

    _openChatRoom(chatId: chatId, otherProfile: profile);
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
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
                'Chat',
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
                  builder: (context, _) => _buildBody(),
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
                'Tìm theo tên hoặc email để nhắn tin',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (!_viewModel.isLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    final entries = _viewModel.entries;
    if (entries.isEmpty) {
      return _MessageView(
        text:
            _viewModel.errorMessage ??
            'Bạn chưa có cuộc trò chuyện nào.\n'
                'Dùng ô tìm kiếm phía trên để tìm người và nhắn tin.',
      );
    }

    // Dòng đầu tiên của nhóm "bạn bè chưa nhắn lần nào" được đặt tiêu đề phía trên
    final firstFriendOnlyIndex = entries.indexWhere(
      (entry) => !entry.hasConversation,
    );

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: _listBottomPadding),
      itemCount: entries.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final isOpening = _viewModel.openingUids.contains(entry.otherUid);

        final tile = _ChatTile(
          entry: entry,
          myUid: widget.user.uid,
          isOpening: isOpening,
          onTap: isOpening ? null : () => _onEntryTap(entry),
        );

        if (index != firstFriendOnlyIndex) return tile;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SectionHeader(text: 'Bạn bè'),
            tile,
          ],
        );
      },
    );
  }
}

/// Tiêu đề nhóm trong danh sách.
class _SectionHeader extends StatelessWidget {
  final String text;

  const _SectionHeader({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.softGray,
        ),
      ),
    );
  }
}

/// Một dòng: ảnh đại diện + tên + tin cuối (hoặc lời mời bắt đầu) + giờ.
class _ChatTile extends StatelessWidget {
  final ChatListEntry entry;
  final String myUid;

  /// Đang tạo chat với người này: hiện vòng xoay thay cho giờ.
  final bool isOpening;
  final VoidCallback? onTap;

  const _ChatTile({
    required this.entry,
    required this.myUid,
    required this.isOpening,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      leading: ChatAvatar(profile: entry.otherProfile, radius: 24),
      title: Text(
        entry.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        _subtitleText(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: AppColors.softGray),
      ),
      trailing: _buildTrailing(),
    );
  }

  /// Đã có cuộc trò chuyện: tin cuối (tin của mình có tiền tố "Bạn: ").
  /// Chưa có: lời mời bắt đầu trò chuyện.
  String _subtitleText() {
    final chat = entry.chat;
    if (chat == null) return 'Bấm để bắt đầu trò chuyện';

    final preview = chat.lastMessage ?? '';
    final isSentByMe = chat.lastSenderId == myUid;
    return isSentByMe ? 'Bạn: $preview' : preview;
  }

  Widget? _buildTrailing() {
    if (isOpening) {
      return const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }

    final lastMessageAt = entry.chat?.lastMessageAt;
    if (lastMessageAt == null) return null;

    return Text(
      ChatTimeFormatter.listLabel(lastMessageAt),
      style: const TextStyle(fontSize: 12, color: AppColors.softGray),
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
