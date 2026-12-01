enum UserRole {
  admin,
  customer;

  String get value => name;

  /// 'user' là giá trị cũ của bản trước, coi như customer.
  static UserRole fromString(String? value) =>
      value == 'admin' ? UserRole.admin : UserRole.customer;
}
