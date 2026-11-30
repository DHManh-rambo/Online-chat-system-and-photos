/// Cấu hình không chứa bí mật.
/// 10.0.2.2 là địa chỉ máy tính của bạn nhìn từ Android emulator.
/// Điện thoại thật: chạy với
///   flutter run --dart-define=API_BASE_URL=http://IP_LAN_CUA_MAY:3000
class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000',
  );
}
