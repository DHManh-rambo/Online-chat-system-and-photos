/// Lỗi của chức năng tìm kiếm, [message] hiển thị thẳng cho người dùng.
class SearchException implements Exception {
  final String message;

  SearchException(this.message);

  @override
  String toString() => message;
}
