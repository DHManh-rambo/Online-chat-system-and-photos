import '../../../../shared/models/public_profile.dart';

abstract class ProfileRepository {
  Future<Map<String, PublicProfile>> fetchProfiles(Iterable<String> uids);
}
