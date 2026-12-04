import '../../../../shared/models/public_profile.dart';
import '../../domain/repositories/profile_repository.dart';
import '../datasources/profile_service.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  final ProfileService _service;

  ProfileRepositoryImpl(this._service);

  @override
  Future<Map<String, PublicProfile>> fetchProfiles(Iterable<String> uids) =>
      _service.fetchProfiles(uids);

  @override
  Future<void> setAllowSearch(String uid, bool value) =>
      _service.setAllowSearch(uid, value);
}
