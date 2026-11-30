import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Màn tạm cho các tab chưa làm (Chat, Friends...).
class PlaceholderTab extends StatelessWidget {
  const PlaceholderTab({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle = 'Tính năng đang được phát triển',
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(
                color: AppColors.iceBlue,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 40, color: AppColors.appleBlue),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.softGray),
            ),
          ],
        ),
      ),
    );
  }
}
