import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/post_model.dart';

class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.name,
    required this.onReact,
    required this.onComment, // Thêm callback cho nút Comment
    this.avatarUrl,
  });

  final PostModel post;
  final String name;
  final String? avatarUrl;
  final ValueChanged<ReactionType> onReact;
  final VoidCallback onComment; // Thêm biến này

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
          _actions(context),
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

  Widget _actions(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => onReact(post.myReaction ?? ReactionType.like),
            onLongPress: () => _showReactionPicker(context),
            child: Row(
              children: [
                if (post.myReaction != null)
                  Text(
                    post.myReaction!.emoji,
                    style: const TextStyle(fontSize: 22),
                  )
                else
                  const Icon(
                    Icons.favorite_border_rounded,
                    size: 22,
                    color: AppColors.softGray,
                  ),

                if (post.reactionCount > 0) ...[
                  const SizedBox(width: 4),
                  Text(
                    '${post.reactionCount}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.softGray,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 20),
          GestureDetector(
            onTap: onComment,
            child: _Action(
              icon: Icons.mode_comment_outlined,
              count: post.commentCount,
            ),
          ),
          const Spacer(),
          if (post.topReactions.isNotEmpty) ...[
            _ReactionStack(types: post.topReactions),
            const SizedBox(width: 12),
          ],
          const Icon(
            Icons.ios_share_rounded,
            size: 22,
            color: AppColors.softGray,
          ),
        ],
      ),
    );
  }

  void _showReactionPicker(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent, // Nền trong suốt để đẹp hơn
      builder: (context) => Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.pureWhite,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: ReactionType.values.map((reaction) {
            return InkWell(
              borderRadius: BorderRadius.circular(50),
              onTap: () {
                Navigator.pop(context); // Đóng bảng chọn
                onReact(reaction); // Gọi callback
              },
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  reaction.emoji,
                  style: const TextStyle(fontSize: 32),
                ),
              ),
            );
          }).toList(),
        ),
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

// Widget phụ trợ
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

class _ReactionStack extends StatelessWidget {
  const _ReactionStack({required this.types});

  final List<ReactionType> types;

  @override
  Widget build(BuildContext context) {
    const size = 22.0;
    const overlap = 14.0;
    return SizedBox(
      width: size + (types.length - 1) * overlap,
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < types.length; i++)
            Positioned(
              left: i * overlap,
              child: Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.pureWhite, width: 1.5),
                ),
                child: Text(
                  types[i].emoji,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
