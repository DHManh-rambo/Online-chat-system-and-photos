import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../search/domain/repositories/search_repository.dart';
import '../../../search/presentation/screens/search_screen.dart';
import '../../../../shared/models/public_profile.dart';
import '../../../profile/presentation/screens/public_profile_screen.dart';
import '../../../../shared/models/public_profile.dart';
import '../../../../shared/models/user_model.dart';
import '../../../post/domain/repositories/post_repository.dart';
import '../../../profile/presentation/screens/public_profile_screen.dart';

/// Tab "Bạn bè". Hiện mới có ô mở màn hình tìm kiếm;
/// danh sách bạn bè và lời mời sẽ bổ sung ở bước kết bạn.
class FriendsScreen extends StatelessWidget {
  final UserModel user;
  final SearchRepository searchRepository;
  final PostRepository postRepository;

  const FriendsScreen({
    super.key,
    required this.user,
    required this.searchRepository,
    required this.postRepository,
  });

  void _openSearch(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchScreen(
          repository: searchRepository,
          onSelected: (profile) => _openProfile(context, profile),
        ),
      ),
    );
  }

  void _openProfile(BuildContext context, PublicProfile profile) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicProfileScreen(
          profile: profile,
          viewer: user,
          postRepository: postRepository,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pearlWhite,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bạn bè',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _openSearch(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, color: Colors.grey.shade600),
                        const SizedBox(width: 12),
                        Text(
                          'Tìm theo tên hoặc email',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    'Danh sách bạn bè sẽ hiển thị ở đây',
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
