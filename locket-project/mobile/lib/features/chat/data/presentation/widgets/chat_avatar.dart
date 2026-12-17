import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../shared/models/public_profile.dart';

/// Ảnh đại diện tròn của người trong chat.
/// [profile] = null nghĩa là không còn hồ sơ (tài khoản đã xóa): hiện biểu tượng người.
class ChatAvatar extends StatelessWidget {
  final PublicProfile? profile;
  final double radius;

  const ChatAvatar({super.key, required this.profile, this.radius = 24});

  @override
  Widget build(BuildContext context) {
    final currentProfile = profile;
    final avatarUrl = currentProfile?.avatarUrl;
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.iceBlue,
      backgroundImage: hasAvatar ? CachedNetworkImageProvider(avatarUrl) : null,
      child: hasAvatar ? null : _buildFallback(currentProfile),
    );
  }

  Widget _buildFallback(PublicProfile? currentProfile) {
    if (currentProfile == null) {
      return Icon(
        Icons.person_rounded,
        size: radius,
        color: AppColors.softGray,
      );
    }
    return Text(
      currentProfile.initials,
      style: TextStyle(
        fontSize: radius * 0.8,
        color: AppColors.appleBlue,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
