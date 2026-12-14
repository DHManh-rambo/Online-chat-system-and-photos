/// Lỗi nghiệp vụ kết bạn, có sẵn thông báo tiếng Việt để hiển thị cho người dùng.
class FriendException implements Exception {
  final String message;

  FriendException(this.message);

  @override
  String toString() => message;
}
