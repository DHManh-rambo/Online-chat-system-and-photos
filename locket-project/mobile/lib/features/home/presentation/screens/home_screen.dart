import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/liquid_glass_nav_bar.dart';
import '../../../../di/injection_container.dart';
import '../../../../shared/models/user_model.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../camera/presentation/screens/camera_screen.dart';
import '../../../chat/data/presentation/screens/chat_list_screen.dart';
import '../../../post/domain/repositories/post_repository.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../friends/presentation/screens/friends_screen.dart';
import 'home_feed_screen.dart';

/// Khung chính sau đăng nhập: 5 tab + menu Liquid Glass.
/// Giữ tên HomeView để AuthGate không phải sửa.
class HomeView extends StatefulWidget {
  final UserModel user;
  final AuthRepository repository;
  final PostRepository postRepository;

  const HomeView({
    super.key,
    required this.user,
    required this.repository,
    required this.postRepository,
  });

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  static const _items = [
    NavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Home',
    ),
    NavItem(
      icon: Icons.photo_camera_outlined,
      activeIcon: Icons.photo_camera_rounded,
      label: 'Camera',
    ),
    NavItem(
      icon: Icons.chat_bubble_outline_rounded,
      activeIcon: Icons.chat_bubble_rounded,
      label: 'Chat',
    ),
    NavItem(
      icon: Icons.people_outline_rounded,
      activeIcon: Icons.people_rounded,
      label: 'Friends',
    ),
    NavItem(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Profile',
    ),
  ];

  int _index = 0;
  final _refresh = ValueNotifier<int>(0);
  final _profileRepository = InjectionContainer.instance.profileRepository;
  final _searchRepository = InjectionContainer.instance.searchRepository;
  final _friendRepository = InjectionContainer.instance.friendRepository;
  final _chatRepository = InjectionContainer.instance.chatRepository;

  @override
  void dispose() {
    _refresh.dispose();
    super.dispose();
  }

  void _onPosted() {
    setState(() => _index = 0);
    _refresh.value++; // báo feed tải lại
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.pearlWhite,
        body: Stack(
          children: [
            IndexedStack(
              index: _index,
              children: [
                HomeFeedScreen(
                  user: widget.user,
                  postRepository: widget.postRepository,
                  profileRepository: _profileRepository,
                  refreshTrigger: _refresh,
                  onOpenCamera: () => setState(() => _index = 1),
                ),
                CameraScreen(
                  postRepository: widget.postRepository,
                  onPosted: _onPosted,
                ),
                ChatListScreen(
                  user: widget.user,
                  chatRepository: _chatRepository,
                  friendRepository: _friendRepository,
                  profileRepository: _profileRepository,
                  searchRepository: _searchRepository,
                ),
                FriendsScreen(
                  user: widget.user,
                  searchRepository: _searchRepository,
                  postRepository: widget.postRepository,
                  friendRepository: _friendRepository,
                  profileRepository: _profileRepository,
                  chatRepository: _chatRepository,
                ),
                ProfileScreen(user: widget.user, repository: widget.repository),
              ],
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LiquidGlassNavBar(
                items: _items,
                currentIndex: _index,
                onTap: (i) => setState(() => _index = i),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
