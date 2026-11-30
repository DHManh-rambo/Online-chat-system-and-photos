import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Bề mặt kính mờ (Liquid Glass). Chỉ dùng cho thanh nổi, toolbar, nút nổi...
/// KHÔNG dùng cho card nội dung.
class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    this.borderRadius = 28,
    this.blurSigma = 24,
    this.tint = 0.72,
    this.padding,
    this.shadow = true,
  });

  final Widget child;
  final double borderRadius;
  final double blurSigma;

  /// Độ đục của lớp trắng (0..1).
  final double tint;
  final EdgeInsetsGeometry? padding;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final highlight = (tint + 0.15).clamp(0.0, 1.0).toDouble();

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: radius,
              // Lớp phản chiếu rất nhẹ ở góc trên trái.
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: highlight),
                  Colors.white.withValues(alpha: tint),
                ],
              ),
              border: Border.all(
                color: AppColors.lightBorder.withValues(alpha: 0.9),
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
