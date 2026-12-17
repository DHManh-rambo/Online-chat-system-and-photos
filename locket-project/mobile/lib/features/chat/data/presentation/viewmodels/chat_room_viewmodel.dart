import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../../core/errors/chat_exception.dart';
import '../../../domain/entities/chat_model.dart';
import '../../../domain/entities/message_model.dart';
import '../../../domain/entities/message_page.dart';
import '../../../domain/repositories/chat_repository.dart';

/// Một phòng chat: tin nhắn realtime, tải thêm tin cũ khi cuộn lên, gửi tin,
/// và trạng thái khóa gửi tin (bị chặn / tài khoản đã xóa).
///
/// Tin nhắn đến từ HAI nguồn:
///   - Stream: [pageSize] tin MỚI NHẤT, cập nhật realtime (gồm tin mình vừa gửi).
///   - Tải một lần: các trang tin CŨ HƠN khi người dùng cuộn lên.
///
/// Mọi tin nhận được đều được GIỮ LẠI trong [_messagesById] theo id.
/// Nhờ vậy khi có tin mới làm cửa sổ stream trượt đi, tin rơi khỏi cửa sổ
/// vẫn còn trong danh sách, không bị hụt tin ở giữa.
class ChatRoomViewModel extends ChangeNotifier {
  ChatRoomViewModel(
    this._repository, {
    required this.chatId,
    required this.myUid,
  }) {
    _watchChat();
    _watchLatestMessages();
  }

  static const pageSize = 30;
  static const _loadErrorMessage = 'Không tải được tin nhắn, vui lòng thử lại';
  static const _genericSendError = 'Đã có lỗi xảy ra, vui lòng thử lại';

  final ChatRepository _repository;
  final String chatId;
  final String myUid;

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  bool _disposed = false;

  // ---------- Tin nhắn ----------

  final Map<String, MessageModel> _messagesById = {};

  /// Mốc cuối của cửa sổ stream, dùng để tải trang cũ đầu tiên.
  Object? _latestWindowLastDocument;

  /// Mốc cuối của trang cũ đã tải gần nhất.
  Object? _olderPagesLastDocument;

  bool _hasLoadedOlderPage = false;
  bool _hasMoreOlder = false;

  /// Tin nhắn, MỚI NHẤT TRƯỚC (hợp với ListView.reverse).
  List<MessageModel> messages = const [];

  /// Đã nhận dữ liệu đầu tiên của tin nhắn.
  bool isLoaded = false;

  bool isLoadingOlder = false;

  /// Tải tin cũ bị lỗi: dừng tự động thử lại, chờ người dùng bấm "Thử lại".
  bool loadOlderFailed = false;

  String? errorMessage;

  bool get hasMoreOlder => _hasMoreOlder;

  // ---------- Phòng chat (cờ khóa) ----------

  ChatModel? _chat;
  bool _isChatLoaded = false;

  /// Lý do không gửi được tin. null nghĩa là gửi được.
  /// Không nói rõ ai chặn ai, vì người bị chặn không được biết mình bị chặn.
  String? get sendingLockedMessage {
    final currentChat = _chat;
    if (currentChat == null) {
      return _isChatLoaded ? 'Cuộc trò chuyện không còn tồn tại' : null;
    }
    if (currentChat.isReadOnly) return 'Tài khoản không tồn tại';
    if (currentChat.isBlocked) {
      return 'Bạn không thể nhắn tin trong cuộc trò chuyện này';
    }
    return null;
  }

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

  // ---------- Lắng nghe ----------

  void _watchChat() {
    _subscriptions.add(
      _repository.watchChat(chatId).listen(
        (chat) {
          _chat = chat;
          _isChatLoaded = true;
          notifyListeners();
        },
        // Không đọc được phòng chat thì giữ trạng thái cũ; server vẫn kiểm tra khi gửi
        onError: (_) {},
      ),
    );
  }

  void _watchLatestMessages() {
    _subscriptions.add(
      _repository
          .watchLatestMessages(chatId, limit: pageSize)
          .listen(_onLatestMessages, onError: _onMessagesError),
    );
  }

  void _onLatestMessages(MessagePage page) {
    _addMessages(page.messages);
    _latestWindowLastDocument = page.lastDocument;

    // Chưa tải trang cũ nào thì "còn tin cũ không" do cửa sổ stream quyết định.
    // Lần phát đầu có thể đến từ bộ nhớ đệm (thiếu tin), lần sau từ server sẽ sửa lại.
    if (!_hasLoadedOlderPage) _hasMoreOlder = page.hasMore;

    isLoaded = true;
    errorMessage = null;
    notifyListeners();
  }

  void _onMessagesError(Object error) {
    errorMessage = _loadErrorMessage;
    isLoaded = true;
    notifyListeners();
  }

  // ---------- Tải tin cũ ----------

  /// Gọi khi người dùng cuộn gần tới tin cũ nhất đang hiển thị.
  Future<void> loadOlder() async {
    if (!isLoaded || !_hasMoreOlder || isLoadingOlder || loadOlderFailed) {
      return;
    }

    final startAfter = _olderPagesLastDocument ?? _latestWindowLastDocument;
    if (startAfter == null) return;

    isLoadingOlder = true;
    notifyListeners();

    try {
      final page = await _repository.loadOlderMessages(
        chatId,
        startAfter: startAfter,
        limit: pageSize,
      );

      _addMessages(page.messages);
      // Trang rỗng thì giữ mốc cũ
      _olderPagesLastDocument = page.lastDocument ?? startAfter;
      _hasLoadedOlderPage = true;
      _hasMoreOlder = page.hasMore;
    } catch (_) {
      loadOlderFailed = true;
    } finally {
      isLoadingOlder = false;
      notifyListeners();
    }
  }

  /// Người dùng bấm "Thử lại" sau khi tải tin cũ bị lỗi.
  Future<void> retryLoadOlder() {
    loadOlderFailed = false;
    return loadOlder();
  }

  // ---------- Gộp và sắp xếp ----------

  /// Thêm hoặc cập nhật tin theo id rồi sắp xếp lại.
  /// Cập nhật theo id còn giúp tin "đang gửi" tự đổi sang "đã gửi" khi server xác nhận.
  void _addMessages(List<MessageModel> incomingMessages) {
    for (final message in incomingMessages) {
      _messagesById[message.id] = message;
    }
    messages = _messagesById.values.toList()..sort(_compareNewestFirst);
  }

  int _compareNewestFirst(MessageModel first, MessageModel second) {
    final firstTime = first.createdAt;
    final secondTime = second.createdAt;

    // Tin vừa gửi chưa có giờ từ server (createdAt null) coi là mới nhất
    if (firstTime == null && secondTime != null) return -1;
    if (firstTime != null && secondTime == null) return 1;

    if (firstTime != null && secondTime != null) {
      final byTime = secondTime.compareTo(firstTime);
      if (byTime != 0) return byTime;
    }

    // Cùng giờ thì so id để thứ tự luôn ổn định
    return second.id.compareTo(first.id);
  }

  // ---------- Hành động ----------

  /// Gửi tin nhắn văn bản. Trả về null nếu ổn, hoặc thông báo lỗi để màn hình hiện lên.
  ///
  /// Mất mạng thì tin nằm trong hàng chờ của Firestore (hiện với isPending = true)
  /// và tự gửi khi có mạng lại; khi đó Future này chưa hoàn thành. Vì vậy màn hình
  /// nên xóa ô nhập NGAY khi bấm gửi, không chờ kết quả.
  Future<String?> sendText(String text) async {
    final trimmedText = text.trim();
    if (trimmedText.isEmpty) return null;

    final lockedMessage = sendingLockedMessage;
    if (lockedMessage != null) return lockedMessage;

    try {
      await _repository.sendTextMessage(
        chatId: chatId,
        senderUid: myUid,
        text: trimmedText,
      );
      return null;
    } on ChatException catch (error) {
      return error.message;
    } catch (_) {
      return _genericSendError;
    }
  }
}
