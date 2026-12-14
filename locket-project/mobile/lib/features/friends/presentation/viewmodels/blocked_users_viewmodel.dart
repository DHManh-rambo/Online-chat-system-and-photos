import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/errors/friend_exception.dart';
import '../../../../shared/models/public_profile.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../domain/repositories/friend_repository.dart';

/// Danh sách những người MÌNH đã chặn (cập nhật realtime) và thao tác bỏ chặn.
///
/// Firestore chỉ trả về UID, nên mỗi lần có dữ liệu mới ViewModel tải thêm
/// public_profiles để lấy tên và ảnh.
class BlockedUsersViewModel extends ChangeNotifier {
  BlockedUsersViewModel(
    this._friendRepository,
    this._profileRepository, {
    required this.myUid,
  }) {
    _subscription = _friendRepository
        .watchBlockedUids(myUid)
        .listen(_onBlockedUidsChanged, onError: _onStreamError);
  }

  static const _loadErrorMessage = 'Không tải được danh sách, vui lòng thử lại';

  final FriendRepository _friendRepository;
  final ProfileRepository _profileRepository;
  final String myUid;

  late final StreamSubscription<List<String>> _subscription;
  bool _disposed = false;

  // Tăng mỗi khi stream phát dữ liệu mới. Việc tải hồ sơ của lượt cũ
  // (chậm hơn lượt mới) bị bỏ qua, tránh ghi đè danh sách mới bằng dữ liệu cũ.
  int _version = 0;

  List<PublicProfile> blockedUsers = const [];
  bool isLoaded = false;
  String? errorMessage;

  /// Những người đang được bỏ chặn (khóa nút của đúng dòng đó).
  final Set<String> busyUids = {};

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription.cancel();
    super.dispose();
  }

  // ---------- Tải danh sách ----------

  Future<void> _onBlockedUidsChanged(List<String> uids) async {
    final version = ++_version;
    final profiles = await _loadProfiles(uids);
    if (_disposed || version != _version) return;

    if (profiles != null) {
      // Hồ sơ không còn (tài khoản đã xóa) thì bỏ qua dòng đó
      blockedUsers = [
        for (final uid in uids)
          if (profiles[uid] != null) profiles[uid]!,
      ];
      errorMessage = null;
    }
    isLoaded = true;
    notifyListeners();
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
    isLoaded = true;
    notifyListeners();
  }

  // ---------- Hành động ----------

  /// Trả về thông báo (thành công hoặc lỗi) để màn hình hiện lên.
  /// Danh sách tự cập nhật nhờ stream.
  Future<String> unblock(PublicProfile profile) async {
    if (!busyUids.add(profile.uid)) return '';
    notifyListeners();

    try {
      await _friendRepository.unblockUser(profile.uid);
      return 'Đã bỏ chặn ${profile.fullName}. '
          'Hai bạn cần kết bạn lại nếu muốn.';
    } on FriendException catch (e) {
      return e.message;
    } catch (_) {
      return 'Đã có lỗi xảy ra, vui lòng thử lại';
    } finally {
      busyUids.remove(profile.uid);
      notifyListeners();
    }
  }
}
