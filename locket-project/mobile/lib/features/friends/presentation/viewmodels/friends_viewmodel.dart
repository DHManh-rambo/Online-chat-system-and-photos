import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/errors/friend_exception.dart';
import '../../../../core/utils/text_normalizer.dart';
import '../../../../shared/models/friend_request.dart';
import '../../../../shared/models/public_profile.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../domain/repositories/friend_repository.dart';

/// Một dòng trong danh sách lời mời: lời mời + hồ sơ của người còn lại.
class RequestEntry {
  final FriendRequest request;
  final PublicProfile profile;

  const RequestEntry(this.request, this.profile);
}

/// Ba danh sách của tab Bạn bè: bạn bè, lời mời đã nhận, lời mời đã gửi.
/// Cả ba cập nhật realtime nhờ lắng nghe Firestore.
///
/// Firestore chỉ trả về UID. Mỗi lần có dữ liệu mới, ViewModel tải thêm
/// public_profiles để lấy tên và ảnh rồi mới đưa lên giao diện.
class FriendsViewModel extends ChangeNotifier {
  FriendsViewModel(
    this._friendRepository,
    this._profileRepository, {
    required this.myUid,
  }) {
    _watchFriends();
    _watchRequests(_friendRepository.watchIncoming(myUid), isIncoming: true);
    _watchRequests(_friendRepository.watchOutgoing(myUid), isIncoming: false);
  }

  static const _loadErrorMessage = 'Không tải được danh sách, vui lòng thử lại';

  final FriendRepository _friendRepository;
  final ProfileRepository _profileRepository;
  final String myUid;

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  bool _disposed = false;

  // Tăng mỗi khi stream phát dữ liệu mới. Việc tải hồ sơ của lượt cũ
  // (chậm hơn lượt mới) sẽ bị bỏ qua, tránh ghi đè danh sách mới bằng dữ liệu cũ.
  int _friendsVersion = 0;
  int _incomingVersion = 0;
  int _outgoingVersion = 0;

  List<PublicProfile> friends = const [];
  List<RequestEntry> incoming = const [];
  List<RequestEntry> outgoing = const [];

  bool isFriendsLoaded = false;
  bool isIncomingLoaded = false;
  bool isOutgoingLoaded = false;
  String? errorMessage;

  /// Các lời mời đang được xử lý (khóa nút của đúng dòng đó).
  final Set<String> busyRequestIds = {};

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

  void _watchFriends() {
    _subscriptions.add(
      _friendRepository.watchFriendUids(myUid).listen((uids) async {
        final version = ++_friendsVersion;
        final profiles = await _loadProfiles(uids);
        if (_disposed || version != _friendsVersion) return;

        if (profiles != null) {
          // Hồ sơ không còn (tài khoản đã xóa) thì bỏ qua dòng đó
          friends = [
            for (final uid in uids)
              if (profiles[uid] != null) profiles[uid]!,
          ]..sort(_compareByName);
        }
        isFriendsLoaded = true;
        notifyListeners();
      }, onError: _onStreamError),
    );
  }

  void _watchRequests(
    Stream<List<FriendRequest>> stream, {
    required bool isIncoming,
  }) {
    _subscriptions.add(
      stream.listen((requests) async {
        final version = isIncoming ? ++_incomingVersion : ++_outgoingVersion;
        final profiles = await _loadProfiles([
          for (final request in requests) request.otherUid(myUid),
        ]);
        if (_disposed) return;
        if (version != (isIncoming ? _incomingVersion : _outgoingVersion)) {
          return;
        }

        if (profiles != null) {
          final entries = [
            for (final request in requests)
              if (profiles[request.otherUid(myUid)] != null)
                RequestEntry(request, profiles[request.otherUid(myUid)]!),
          ];
          if (isIncoming) {
            incoming = entries;
          } else {
            outgoing = entries;
          }
        }
        if (isIncoming) {
          isIncomingLoaded = true;
        } else {
          isOutgoingLoaded = true;
        }
        notifyListeners();
      }, onError: _onStreamError),
    );
  }

  /// Trả về null nếu tải lỗi (đã ghi errorMessage), giữ nguyên danh sách đang hiển thị.
  Future<Map<String, PublicProfile>?> _loadProfiles(List<String> uids) async {
    if (uids.isEmpty) return const {};
    try {
      return await _profileRepository.fetchProfiles(uids);
    } catch (_) {
      errorMessage = _loadErrorMessage;
      return null;
    }
  }

  void _onStreamError(Object error) {
    errorMessage = _loadErrorMessage;
    isFriendsLoaded = true;
    isIncomingLoaded = true;
    isOutgoingLoaded = true;
    notifyListeners();
  }

  int _compareByName(PublicProfile a, PublicProfile b) {
    return normalizeText(a.fullName).compareTo(normalizeText(b.fullName));
  }

  // ---------- Hành động ----------
  // Trả về thông báo để màn hình hiện lên. Danh sách tự cập nhật qua stream.

  Future<String> acceptRequest(RequestEntry entry) => _run(
    entry,
    () => _friendRepository.acceptRequest(entry.request.id),
    'Đã chấp nhận lời mời',
  );

  Future<String> declineRequest(RequestEntry entry) => _run(
    entry,
    () => _friendRepository.declineRequest(entry.request.id),
    'Đã từ chối lời mời',
  );

  Future<String> cancelRequest(RequestEntry entry) => _run(
    entry,
    () => _friendRepository.cancelRequest(entry.request.id),
    'Đã hủy lời mời',
  );

  Future<String> _run(
    RequestEntry entry,
    Future<void> Function() action,
    String successMessage,
  ) async {
    final requestId = entry.request.id;
    if (!busyRequestIds.add(requestId)) return '';
    notifyListeners();

    try {
      await action();
      return successMessage;
    } on FriendException catch (e) {
      return e.message;
    } catch (_) {
      return 'Đã có lỗi xảy ra, vui lòng thử lại';
    } finally {
      busyRequestIds.remove(requestId);
      notifyListeners();
    }
  }
}
