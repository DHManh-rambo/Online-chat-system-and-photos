import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/post_model.dart';

class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.name,
    this.avatarUrl,
  });

  final PostModel post;
  final String name;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(),
          const SizedBox(height: 12),
          _image(),
          const SizedBox(height: 10),
          _actions(),
          if (post.caption.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                post.caption,
                style: const TextStyle(fontSize: 14, height: 1.35),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _header() {
    final url = avatarUrl;
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: AppColors.iceBlue,
          backgroundImage: (url != null && url.isNotEmpty)
              ? CachedNetworkImageProvider(url)
              : null,
          child: (url == null || url.isEmpty)
              ? Text(
                  name.isEmpty
                      ? '?'
                      : name.trim().characters.first.toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.appleBlue,
                    fontWeight: FontWeight.w600,
                  ),
                )
              : null,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                _timeAgo(post.createdAt),
                style: const TextStyle(fontSize: 12, color: AppColors.softGray),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _image() {
    final ratio = post.aspectRatio.clamp(0.75, 1.33).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: ratio,
        child: CachedNetworkImage(
          imageUrl: post.imageUrl,
          fit: BoxFit.cover,
          placeholder: (_, _) => const ColoredBox(color: AppColors.pearlWhite),
          errorWidget: (_, _, _) => const ColoredBox(
            color: AppColors.pearlWhite,
            child: Center(
              child: Icon(
                Icons.broken_image_outlined,
                color: AppColors.softGray,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _actions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          _Action(
            icon: Icons.favorite_border_rounded,
            count: post.reactionCount,
          ),
          const SizedBox(width: 20),
          _Action(icon: Icons.mode_comment_outlined, count: post.commentCount),
          const Spacer(),
          const Icon(
            Icons.ios_share_rounded,
            size: 22,
            color: AppColors.softGray,
          ),
        ],
      ),
    );
  }

  static String _timeAgo(DateTime? t) {
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'Vừa xong';
    if (d.inHours < 1) return '${d.inMinutes} phút trước';
    if (d.inDays < 1) return '${d.inHours} giờ trước';
    if (d.inDays < 7) return '${d.inDays} ngày trước';
    return '${t.day.toString().padLeft(2, '0')}/'
        '${t.month.toString().padLeft(2, '0')}/${t.year}';
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.count});

  final IconData icon;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 22, color: AppColors.softGray),
        if (count > 0) ...[
          const SizedBox(width: 4),
          Text(
            '$count',
            style: const TextStyle(fontSize: 13, color: AppColors.softGray),
          ),
        ],
      ],
    );
  }
}
