import '../features/auth/data/datasources/firebase_auth_service.dart';
import '../features/auth/data/repositories/auth_repository_impl.dart';
import '../features/auth/domain/repositories/auth_repository.dart';
import '../features/post/data/datasources/post_service.dart';
import '../features/post/data/repositories/post_repository_impl.dart';
import '../features/post/domain/repositories/post_repository.dart';
import '../features/profile/data/datasources/profile_service.dart';
import '../features/profile/data/repositories/profile_repository_impl.dart';
import '../features/profile/domain/repositories/profile_repository.dart';

/// Container DI đơn giản: khởi tạo một lần ở [main], cung cấp singleton
/// cho toàn bộ app. Khi dự án lớn hơn có thể thay bằng get_it/riverpod.
class InjectionContainer {
  InjectionContainer._();

  static final InjectionContainer instance = InjectionContainer._();

  late final AuthRepository authRepository;
  late final PostRepository postRepository;
  late final ProfileRepository profileRepository;

  Future<void> init() async {
    // Datasources
    final authService = FirebaseAuthService();
    final postService = PostService();
    final profileService = ProfileService();

    // Repositories (domain interface ← data impl)
    authRepository = AuthRepositoryImpl(authService);
    postRepository = PostRepositoryImpl(postService);
    profileRepository = ProfileRepositoryImpl(profileService);
  }
}
