/// Lỗi đã được Việt hóa, hiển thị thẳng cho người dùng
/// (cùng ý tưởng với AuthException).
class PostException implements Exception {
  final String message;

  PostException(this.message);

  @override
  String toString() => message;
}
