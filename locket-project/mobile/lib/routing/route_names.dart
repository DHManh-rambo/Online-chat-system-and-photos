/// Tên các route dạng hằng số để tránh viết chuỗi rải rác.
/// Hiện tại AuthGate quản lý luồng chính; các route dưới đây dùng khi
/// cần `Navigator.pushNamed`.
abstract final class RouteNames {
  static const login = '/login';
  static const register = '/register';
  static const verifyEmail = '/verify-email';
  static const setPassword = '/set-password';
  static const home = '/home';
  static const createPost = '/post/create';
  static const admin = '/admin';
}
