import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../../core/errors/chat_exception.dart';
import '../../../../../core/utils/text_normalizer.dart';
import '../../../../../shared/models/public_profile.dart';
import '../../../../friends/domain/repositories/friend_repository.dart';
import '../../../../profile/domain/repositories/profile_repository.dart';
import '../../../domain/entities/chat_model.dart';
import '../../../domain/repositories/chat_repository.dart';

/// Một dòng trong danh sách chat. Có hai loại:
///   - Cuộc trò chuyện đã có tin nhắn: [chat] khác null.
///   - Bạn bè chưa nhắn lần nào: [chat] là null, bấm vào để bắt đầu trò chuyện.
class ChatListEntry {
  /// Tên hiển thị khi không còn hồ sơ của người kia (tài khoản đã bị xóa).
  static const unavailableAccountName = 'Tài khoản không tồn tại';

  final String otherUid;

  /// null khi không tìm thấy hồ sơ công khai của người kia.
  final PublicProfile? otherProfile;

  /// null nghĩa là chưa có cuộc trò chuyện nào với người này.
  final ChatModel? chat;

  const ChatListEntry({
    required this.otherUid,
    required this.otherProfile,
    required this.chat,
  });

  bool get hasConversation => chat != null;

  String get displayName => otherProfile?.fullName ?? unavailableAccountName;
}

/// Kết quả của việc mở chat: thành công (có chatId), thất bại (có thông báo lỗi),
/// hoặc bị bỏ qua vì lần mở trước chưa xong (cả hai đều null).
class OpenChatResult {
  final String? chatId;
  final String? errorMessage;

  const OpenChatResult.success(String this.chatId) : errorMessage = null;
  const OpenChatResult.failure(String this.errorMessage) : chatId = null;
  const OpenChatResult.ignored() : chatId = null, errorMessage = null;
}

/// Danh sách của tab Chat, cập nhật realtime, gồm:
///   1. Các cuộc trò chuyện đã có tin nhắn (mới nhất trước).
///   2. Bạn bè chưa nhắn lần nào (xếp theo tên).
///
/// Firestore chỉ trả về UID, nên mỗi lần có dữ liệu mới ViewModel tải thêm
/// public_profiles để lấy tên và ảnh. Hồ sơ đã tải được nhớ lại, nên khi chỉ
/// có tin nhắn mới (cùng những người cũ) sẽ không phải tải lại.
class ChatListViewModel extends ChangeNotifier {
  ChatListViewModel(
    this._chatRepository,
    this._friendRepository,
    this._profileRepository, {
    required this.myUid,
  }) {
    _subscriptions.add(
      _chatRepository.watchMyChats(myUid).listen((chats) {
        _latestChats = chats;
        _rebuildEntries();
      }, onError: _onStreamError),
    );
    _subscriptions.add(
      _friendRepository.watchFriendUids(myUid).listen((friendUids) {
        _latestFriendUids = friendUids;
        _rebuildEntries();
      }, onError: _onStreamError),
    );
  }

  static const _loadErrorMessage = 'Không tải được danh sách, vui lòng thử lại';
  static const _genericOpenError = 'Đã có lỗi xảy ra, vui lòng thử lại';

  final ChatRepository _chatRepository;
  final FriendRepository _friendRepository;
  final ProfileRepository _profileRepository;
  final String myUid;

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  bool _disposed = false;

  // Dữ liệu mới nhất của hai nguồn. null nghĩa là nguồn đó chưa phát lần nào.
  List<ChatModel>? _latestChats;
  List<String>? _latestFriendUids;

  // Tăng mỗi lần dựng lại danh sách. Việc tải hồ sơ của lượt cũ
  // (chậm hơn lượt mới) bị bỏ qua, tránh ghi đè danh sách mới bằng dữ liệu cũ.
  int _version = 0;

  /// Hồ sơ đã tải, tra theo uid.
  final Map<String, PublicProfile> _profilesByUid = {};

  /// Uid đã hỏi nhưng không có hồ sơ (tài khoản đã xóa), để khỏi hỏi lại mỗi lần.
  final Set<String> _unavailableUids = {};

  List<ChatListEntry> entries = const [];
  bool isLoaded = false;
  String? errorMessage;

  /// Những người đang được mở chat (khóa dòng đó để không bấm đúp).
  final Set<String> openingUids = {};

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }

  // ---------- Dựng danh sách ----------

  Future<void> _rebuildEntries() async {
    final chats = _latestChats;
    final friendUids = _latestFriendUids;

    // Chờ cả hai nguồn có dữ liệu đầu tiên để danh sách không bị nhảy
    if (chats == null || friendUids == null) return;

    final version = ++_version;

    // Chat vừa tạo mà chưa ai nhắn thì chưa tính là cuộc trò chuyện
    final conversations = chats
        .where((chat) => chat.isDirect && chat.hasMessages)
        .toList();

    final neededUids = <String>{
      for (final chat in conversations)
        if (chat.otherUid(myUid) case final uid?) uid,
      ...friendUids,
    };

    final isProfilesReady = await _loadMissingProfiles(neededUids);
    if (_disposed || version != _version) return;

    if (isProfilesReady) {
      entries = _buildEntries(conversations, friendUids);
      errorMessage = null;
    }
    isLoaded = true;
    notifyListeners();
  }

  /// Tải hồ sơ của những người chưa có trong bộ nhớ.
  /// Trả về false nếu tải lỗi (đã ghi errorMessage), giữ nguyên danh sách đang hiển thị.
  Future<bool> _loadMissingProfiles(Set<String> uids) async {
    final missingUids = uids.where((uid) => !_isProfileKnown(uid)).toSet();
    if (missingUids.isEmpty) return true;

    try {
      final fetchedProfiles = await _profileRepository.fetchProfiles(
        missingUids,
      );
      _profilesByUid.addAll(fetchedProfiles);
      _unavailableUids.addAll(
        missingUids.where((uid) => !fetchedProfiles.containsKey(uid)),
      );
      return true;
    } catch (_) {
      errorMessage = _loadErrorMessage;
      return false;
    }
  }

  bool _isProfileKnown(String uid) {
    return _profilesByUid.containsKey(uid) || _unavailableUids.contains(uid);
  }

  List<ChatListEntry> _buildEntries(
    List<ChatModel> conversations,
    List<String> friendUids,
  ) {
    // Phần 1: cuộc trò chuyện, giữ nguyên thứ tự từ Firestore (mới nhất trước)
    final conversationEntries = <ChatListEntry>[];
    final uidsWithConversation = <String>{};

    for (final chat in conversations) {
      final otherUid = chat.otherUid(myUid);
      if (otherUid == null) continue; // dữ liệu chat bị hỏng

      uidsWithConversation.add(otherUid);
      conversationEntries.add(
        ChatListEntry(
          otherUid: otherUid,
          otherProfile: _profilesByUid[otherUid],
          chat: chat,
        ),
      );
    }

    // Phần 2: bạn bè chưa nhắn lần nào. Bỏ qua bạn không còn hồ sơ (tài khoản đã xóa).
    final friendEntries = <ChatListEntry>[
      for (final uid in friendUids)
        if (!uidsWithConversation.contains(uid) && _profilesByUid[uid] != null)
          ChatListEntry(
            otherUid: uid,
            otherProfile: _profilesByUid[uid],
            chat: null,
          ),
    ]..sort(_compareByName);

    return [...conversationEntries, ...friendEntries];
  }

  int _compareByName(ChatListEntry first, ChatListEntry second) {
    return normalizeText(
      first.displayName,
    ).compareTo(normalizeText(second.displayName));
  }

  void _onStreamError(Object error) {
    errorMessage = _loadErrorMessage;
    isLoaded = true;
    notifyListeners();
  }

  // ---------- Hành động ----------

  /// Tạo hoặc lấy chat direct với [otherUid]. Dùng cho bạn bè chưa nhắn lần nào
  /// và cho người chọn từ kết quả tìm kiếm. Backend kiểm tra chặn khi tạo chat.
  Future<OpenChatResult> openChat(String otherUid) async {
    if (!openingUids.add(otherUid)) return const OpenChatResult.ignored();
    notifyListeners();

    try {
      final chatId = await _chatRepository.openDirectChat(otherUid);
      return OpenChatResult.success(chatId);
    } on ChatException catch (error) {
      return OpenChatResult.failure(error.message);
    } catch (_) {
      return const OpenChatResult.failure(_genericOpenError);
    } finally {
      openingUids.remove(otherUid);
      notifyListeners();
    }
  }
}
