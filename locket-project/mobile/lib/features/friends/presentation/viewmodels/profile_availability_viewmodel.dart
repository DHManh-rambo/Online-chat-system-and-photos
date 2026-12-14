import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/repositories/friend_repository.dart';

enum ProfileAvailability {
  loading,

  /// Xem được trang này (kể cả khi chính mình đã chặn họ)
  available,

  /// Họ đã chặn mình: hiện như tài khoản không tồn tại
  unavailable,

  /// Không kiểm tra được (lỗi mạng...): cho người dùng bấm thử lại
  failed,
}

/// Quyết định có cho mở trang cá nhân của một người hay không.
///
/// Người bị chặn KHÔNG được biết mình bị chặn, nên không đọc được collection blocks.
/// Phải hỏi backend: fetchHiddenUids() trả về danh sách gộp cả hai chiều chặn, không nhãn.
///   - Họ không nằm trong danh sách          -> xem bình thường
///   - Nằm trong danh sách vì MÌNH chặn họ   -> vẫn xem được (để bấm Bỏ chặn)
///   - Nằm trong danh sách vì HỌ chặn mình   -> "Không tìm thấy tài khoản"
///
/// Kiểm tra lại mỗi khi MÌNH chặn / bỏ chặn họ (ví dụ hai bên chặn nhau, mình bỏ chặn:
/// họ vẫn chặn mình nên trang phải chuyển thành "Không tìm thấy tài khoản").
/// Giới hạn: nếu HỌ chặn mình trong lúc mình đang mở trang thì mình không có cách nào biết
/// (không đọc được blocks của họ). Mở lại trang là thấy đúng, và mọi thao tác vẫn bị server từ chối.
class ProfileAvailabilityViewModel extends ChangeNotifier {
  ProfileAvailabilityViewModel(
    this._repository, {
    required this.myUid,
    required this.otherUid,
  }) {
    load();
    _watchMyBlock();
  }

  final FriendRepository _repository;
  final String myUid;
  final String otherUid;

  StreamSubscription<bool>? _blockSubscription;
  bool? _lastIsBlockedByMe;
  bool _disposed = false;

  // Tăng mỗi lần kiểm tra. Kết quả của lượt cũ (về chậm hơn lượt mới) bị bỏ qua.
  int _loadVersion = 0;

  ProfileAvailability availability = ProfileAvailability.loading;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _blockSubscription?.cancel();
    super.dispose();
  }

  /// Theo dõi việc MÌNH chặn / bỏ chặn họ để kiểm tra lại quyền xem.
  void _watchMyBlock() {
    if (myUid == otherUid) return;

    _blockSubscription = _repository
        .watchIsBlockedByMe(myUid, otherUid)
        .listen((isBlockedByMe) {
          // Lần phát đầu tiên chỉ là trạng thái ban đầu, load() đã xử lý rồi
          final hasChanged =
              _lastIsBlockedByMe != null && _lastIsBlockedByMe != isBlockedByMe;
          _lastIsBlockedByMe = isBlockedByMe;

          if (hasChanged) load(silent: true);
        }, onError: (_) {});
  }

  /// [silent] = true: kiểm tra lại mà KHÔNG chuyển sang màn hình chờ,
  /// để trang đang xem không bị dựng lại. Lỗi thì giữ nguyên trạng thái hiện tại.
  Future<void> load({bool silent = false}) async {
    // Trang của chính mình thì luôn xem được
    if (myUid == otherUid) {
      availability = ProfileAvailability.available;
      return;
    }

    final version = ++_loadVersion;

    if (!silent) {
      availability = ProfileAvailability.loading;
      notifyListeners();
    }

    try {
      final (hiddenUids, isBlockedByMe) = await (
        _repository.fetchHiddenUids(),
        _repository.watchIsBlockedByMe(myUid, otherUid).first,
      ).wait;
      if (_disposed || version != _loadVersion) return;

      final isHiddenByThem = hiddenUids.contains(otherUid) && !isBlockedByMe;

      availability = isHiddenByThem
          ? ProfileAvailability.unavailable
          : ProfileAvailability.available;
    } catch (_) {
      if (_disposed || version != _loadVersion) return;

      // Không đoán bừa: lỗi thì cho thử lại, không mở trang khi chưa chắc chắn.
      // Kiểm tra âm thầm mà lỗi thì giữ nguyên, không làm hỏng trang đang xem.
      if (silent) return;
      availability = ProfileAvailability.failed;
    }
    notifyListeners();
  }
}
