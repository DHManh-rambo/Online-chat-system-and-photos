import '../features/auth/data/datasources/firebase_auth_service.dart';
import '../features/auth/data/repositories/auth_repository_impl.dart';
import '../features/auth/domain/repositories/auth_repository.dart';
import '../features/post/data/datasources/post_service.dart';
import '../features/post/data/repositories/post_repository_impl.dart';
import '../features/post/domain/repositories/post_repository.dart';
import '../features/profile/data/datasources/profile_service.dart';
import '../features/profile/data/repositories/profile_repository_impl.dart';
import '../features/profile/domain/repositories/profile_repository.dart';
import '../features/search/data/datasources/search_service.dart';
import '../features/search/data/repositories/search_repository_impl.dart';
import '../features/search/domain/repositories/search_repository.dart';
import '../features/friends/data/datasources/friend_service.dart';
import '../features/friends/data/repositories/friend_repository_impl.dart';
import '../features/friends/domain/repositories/friend_repository.dart';
import '../features/chat/data/datasources/chat_service.dart';
import '../features/chat/data/repositories/chat_repository_impl.dart';
import '../features/chat/domain/repositories/chat_repository.dart';

/// Container DI đơn giản: khởi tạo một lần ở [main], cung cấp singleton
/// cho toàn bộ app. Khi dự án lớn hơn có thể thay bằng get_it/riverpod.
class InjectionContainer {
  InjectionContainer._();

  static final InjectionContainer instance = InjectionContainer._();

  late final AuthRepository authRepository;
  late final PostRepository postRepository;
  late final ProfileRepository profileRepository;
  late final SearchRepository searchRepository;
  late final FriendRepository friendRepository;
  late final ChatRepository chatRepository;

  Future<void> init() async {
    // Datasources
    final authService = FirebaseAuthService();
    final postService = PostService();
    final profileService = ProfileService();
    final searchService = SearchService();
    final friendService = FriendService();
    final chatService = ChatService();

    // Repositories (domain interface ← data impl)
    authRepository = AuthRepositoryImpl(authService);
    postRepository = PostRepositoryImpl(postService);
    profileRepository = ProfileRepositoryImpl(profileService);
    searchRepository = SearchRepositoryImpl(searchService);
    friendRepository = FriendRepositoryImpl(friendService);
    chatRepository = ChatRepositoryImpl(chatService);
  }
}
