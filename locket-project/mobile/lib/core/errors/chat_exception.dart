/// Lỗi nghiệp vụ chat, có sẵn thông báo tiếng Việt để hiển thị cho người dùng.
class ChatException implements Exception {
  final String message;

  ChatException(this.message);

  @override
  String toString() => message;
}
