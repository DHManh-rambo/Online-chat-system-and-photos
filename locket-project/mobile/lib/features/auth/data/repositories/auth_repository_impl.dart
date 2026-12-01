import '../../domain/repositories/auth_repository.dart';
import '../../../../shared/models/user_model.dart';
import '../datasources/firebase_auth_service.dart';

/// Bọc [FirebaseAuthService] thành hợp đồng [AuthRepository] cho tầng domain.
class AuthRepositoryImpl implements AuthRepository {
  final FirebaseAuthService _authService;

  AuthRepositoryImpl(this._authService);

  @override
  Stream<String?> get authStateChanges =>
      _authService.authStateChanges.map((user) => user?.uid);

  @override
  bool get isEmailVerified => _authService.isEmailVerified;

  @override
  Stream<UserModel?> watchUser(String uid) => _authService.watchUser(uid);

  @override
  Future<void> startRegistration({
    required String fullName,
    required String phone,
    required String email,
    required DateTime dateOfBirth,
  }) {
    return _authService.startRegistration(
      fullName: fullName,
      phone: phone,
      email: email,
      dateOfBirth: dateOfBirth,
    );
  }

  @override
  Future<void> resendVerificationEmail() =>
      _authService.resendVerificationEmail();

  @override
  Future<bool> refreshEmailVerified() => _authService.refreshEmailVerified();

  @override
  Future<void> completeRegistration(String newPassword) =>
      _authService.completeRegistration(newPassword);

  @override
  Future<void> cancelRegistration() => _authService.cancelRegistration();

  @override
  Future<UserModel> login({required String email, required String password}) =>
      _authService.login(email: email, password: password);

  @override
  Future<void> logout() => _authService.logout();

  @override
  Future<void> sendPasswordReset(String email) =>
      _authService.sendPasswordReset(email);
}
