import '../../../../shared/models/user_model.dart';

/// Hợp đồng nghiệp vụ cho Auth. Domain không phụ thuộc Firebase —
/// nên [authStateChanges] trả về `uid` (String?) thay vì `User`.
abstract class AuthRepository {
  /// Phát uid mỗi khi trạng thái đăng nhập thay đổi (null = chưa đăng nhập).
  Stream<String?> get authStateChanges;

  bool get isEmailVerified;

  Stream<UserModel?> watchUser(String uid);

  Future<void> startRegistration({
    required String fullName,
    required String phone,
    required String email,
    required DateTime dateOfBirth,
  });

  Future<void> resendVerificationEmail();

  Future<bool> refreshEmailVerified();

  Future<void> completeRegistration(String newPassword);

  Future<void> cancelRegistration();

  Future<UserModel> login({required String email, required String password});

  Future<void> logout();

  Future<void> sendPasswordReset(String email);
}
