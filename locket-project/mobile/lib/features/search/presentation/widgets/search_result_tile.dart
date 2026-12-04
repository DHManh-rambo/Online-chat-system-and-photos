import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../shared/models/public_profile.dart';

/// Một dòng kết quả: ảnh đại diện + tên.
class SearchResultTile extends StatelessWidget {
  final PublicProfile profile;
  final VoidCallback? onTap;

  const SearchResultTile({super.key, required this.profile, this.onTap});

  @override
  Widget build(BuildContext context) {
    final avatarUrl = profile.avatarUrl;

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: CircleAvatar(
        radius: 24,
        backgroundImage: avatarUrl == null
            ? null
            : CachedNetworkImageProvider(avatarUrl),
        child: avatarUrl == null ? Text(profile.initials) : null,
      ),
      title: Text(
        profile.fullName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}
