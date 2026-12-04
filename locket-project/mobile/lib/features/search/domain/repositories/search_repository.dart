import '../../../../shared/models/public_profile.dart';

abstract class SearchRepository {
  /// Tìm theo tên (tiền tố) hoặc email (chính xác).
  /// Chỉ trả thông tin công khai.
  Future<List<PublicProfile>> searchUsers(String query);
}
