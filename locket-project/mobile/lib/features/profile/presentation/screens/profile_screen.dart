import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../di/injection_container.dart';
import '../../../../shared/models/user_model.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../friends/presentation/screens/blocked_users_screen.dart';
import '../widgets/allow_search_tile.dart';

class ProfileScreen extends StatelessWidget {
  final UserModel user;
  final AuthRepository repository;

  const ProfileScreen({
    super.key,
    required this.user,
    required this.repository,
  });

  @override
  Widget build(BuildContext context) {
    final avatar = user.avatarUrl;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 130),
        children: [
          Center(
            child: CircleAvatar(
              radius: 52,
              backgroundColor: AppColors.iceBlue,
              backgroundImage: avatar != null ? NetworkImage(avatar) : null,
              child: avatar == null
                  ? Text(
                      user.initials,
                      style: const TextStyle(
                        fontSize: 38,
                        color: AppColors.appleBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              user.fullName,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 24),
          Container(
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.lightBorder),
            ),
            child: Column(
              children: [
                _row(Icons.mail_outline_rounded, 'Email', user.email),
                if (user.phone != null)
                  _row(Icons.phone_outlined, 'Số điện thoại', user.phone!),
                if (user.dateOfBirthText != null)
                  _row(Icons.cake_outlined, 'Ngày sinh', user.dateOfBirthText!),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: AppColors.pureWhite,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AppColors.lightBorder),
            ),
            child: AllowSearchTile(
              uid: user.uid,
              repository: InjectionContainer.instance.profileRepository,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: AppColors.pureWhite,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AppColors.lightBorder),
            ),
            child: ListTile(
              leading: const Icon(Icons.block_rounded, color: AppColors.softGray),
              title: const Text('Người đã chặn'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => BlockedUsersScreen(
                    friendRepository: InjectionContainer.instance.friendRepository,
                    profileRepository: InjectionContainer.instance.profileRepository,
                    myUid: user.uid,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => repository.logout(),
            icon: const Icon(Icons.logout),
            label: const Text('Đăng xuất'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.appleBlue,
              side: const BorderSide(color: AppColors.lightBorder),
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return ListTile(
      leading: Icon(icon, color: AppColors.softGray),
      title: Text(
        label,
        style: const TextStyle(fontSize: 12, color: AppColors.softGray),
      ),
      subtitle: Text(
        value,
        style: const TextStyle(fontSize: 15, color: AppColors.graphite),
      ),
    );
  }
}
