import '../../../../shared/models/public_profile.dart';
import '../../domain/repositories/search_repository.dart';
import '../datasources/search_service.dart';

class SearchRepositoryImpl implements SearchRepository {
  final SearchService _service;

  SearchRepositoryImpl(this._service);

  @override
  Future<List<PublicProfile>> searchUsers(String query) =>
      _service.searchUsers(query);
}
