enum UserStatus {
  pending, // chờ xác thực email / chưa đặt mật khẩu
  active, // hoạt động
  locked; // bị khóa

  String get value => name;

  /// Giá trị lạ -> locked cho an toàn.
  static UserStatus fromString(String? value) {
    switch (value) {
      case 'pending':
        return UserStatus.pending;
      case 'active':
        return UserStatus.active;
      default:
        return UserStatus.locked;
    }
  }
}
