import '../../../../shared/models/public_profile.dart';

abstract class ProfileRepository {
  Future<Map<String, PublicProfile>> fetchProfiles(Iterable<String> uids);

  /// Bật/tắt việc người khác tìm thấy mình.
  Future<void> setAllowSearch(String uid, bool value);
}
