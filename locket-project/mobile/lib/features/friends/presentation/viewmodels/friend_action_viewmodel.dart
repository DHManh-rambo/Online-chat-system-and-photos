import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/errors/friend_exception.dart';
import '../../../../shared/models/friend_request.dart';
import '../../domain/repositories/friend_repository.dart';

/// Quan hệ giữa mình và người đang xem.
enum FriendRelation {
  /// Mình đã chặn người này: hiện nút Bỏ chặn
  blockedByMe,

  /// Chưa có gì (hoặc lời mời cũ đã bị từ chối / hủy)
  none,
  friends,

  /// Mình đã gửi, đang chờ họ trả lời
  requestSent,

  /// Họ đã gửi, đang chờ mình trả lời
  requestReceived,
}

/// Quan hệ giữa mình và MỘT người cụ thể, kèm các hành động tương ứng.
/// Phục vụ nút Kết bạn / Bỏ chặn trên trang cá nhân.
///
/// Trạng thái suy ra từ 4 document, mỗi cái một stream:
///   blocks/{mình_họ}           -> mình đã chặn họ?
///   friendships/{cặp}          -> đã là bạn?
///   friend_requests/{mình_họ}  -> mình đã gửi?
///   friend_requests/{họ_mình}  -> họ đã gửi?
/// Đây chỉ để HIỂN THỊ. Mọi điều kiện thật đều do server kiểm tra lại khi bấm nút.
class FriendActionViewModel extends ChangeNotifier {
  FriendActionViewModel(
    this._repository, {
    required this.myUid,
    required this.otherUid,
  }) {
    _listen<bool>(
      _repository.watchIsBlockedByMe(myUid, otherUid),
      (value) => _isBlockedByMe = value,
    );
    _listen<bool>(
      _repository.watchIsFriend(myUid, otherUid),
      (value) => _isFriend = value,
    );
    _listen<String?>(
      _repository.watchRequestStatus(myUid, otherUid),
      (value) => _sentStatus = value,
    );
    _listen<String?>(
      _repository.watchRequestStatus(otherUid, myUid),
      (value) => _receivedStatus = value,
    );
  }

  static const _sourceCount = 4;

  final FriendRepository _repository;
  final String myUid;
  final String otherUid;

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  int _sourcesReady = 0;
  bool _disposed = false;

  bool _isBlockedByMe = false;
  bool _isFriend = false;
  String? _sentStatus;
  String? _receivedStatus;

  /// Đang gọi API: khóa nút để không bấm đúp.
  bool isBusy = false;

  /// Đã nhận dữ liệu đầu tiên từ cả 4 nguồn (trước đó nút hiện vòng xoay).
  bool get isReady => _sourcesReady >= _sourceCount;

  FriendRelation get relation {
    // Chặn thắng mọi trạng thái khác nên kiểm tra trước
    if (_isBlockedByMe) return FriendRelation.blockedByMe;
    if (_isFriend) return FriendRelation.friends;
    if (_sentStatus == 'pending') return FriendRelation.requestSent;
    if (_receivedStatus == 'pending') return FriendRelation.requestReceived;
    return FriendRelation.none;
  }

  // ID lời mời xác định từ hai uid, không cần lưu thêm
  String get _sentRequestId => friendRequestId(myUid, otherUid);
  String get _receivedRequestId => friendRequestId(otherUid, myUid);

  void _listen<T>(Stream<T> stream, void Function(T value) apply) {
    var gotFirstEvent = false;

    void markReady() {
      if (!gotFirstEvent) {
        gotFirstEvent = true;
        _sourcesReady++;
      }
    }

    _subscriptions.add(
      stream.listen(
        (value) {
          apply(value);
          markReady();
          notifyListeners();
        },
        // Đọc lỗi thì coi như chưa có quan hệ; server vẫn kiểm tra lại khi bấm nút
        onError: (_) {
          markReady();
          notifyListeners();
        },
      ),
    );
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

  // ---------- Hành động ----------
  // Mỗi hàm trả về thông báo (thành công hoặc lỗi) để màn hình hiện lên.
  // Giao diện tự đổi nhờ stream, không cần cập nhật tay.

  Future<String> sendRequest() => _run(() async {
    final autoAccepted = await _repository.sendRequest(otherUid);
    return autoAccepted
        ? 'Hai bạn đã trở thành bạn bè'
        : 'Đã gửi lời mời kết bạn';
  });

  Future<String> cancelRequest() => _run(() async {
    await _repository.cancelRequest(_sentRequestId);
    return 'Đã hủy lời mời';
  });

  Future<String> acceptRequest() => _run(() async {
    await _repository.acceptRequest(_receivedRequestId);
    return 'Hai bạn đã trở thành bạn bè';
  });

  Future<String> declineRequest() => _run(() async {
    await _repository.declineRequest(_receivedRequestId);
    return 'Đã từ chối lời mời';
  });

  Future<String> unfriend() => _run(() async {
    await _repository.unfriend(otherUid);
    return 'Đã hủy kết bạn';
  });

  Future<String> unblock() => _run(() async {
    await _repository.unblockUser(otherUid);
    return 'Đã bỏ chặn. Hai bạn cần kết bạn lại nếu muốn.';
  });

  Future<String> _run(Future<String> Function() action) async {
    if (isBusy) return '';

    isBusy = true;
    notifyListeners();
    try {
      return await action();
    } on FriendException catch (e) {
      return e.message;
    } catch (_) {
      return 'Đã có lỗi xảy ra, vui lòng thử lại';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }
}
