import 'package:flutter/material.dart';

/// Bảng màu Pearl White + Apple Blue (70% trung tính / 20% phụ / 10% nhấn).
abstract final class AppColors {
  static const pearlWhite = Color(0xFFF5F5F7); // nền ứng dụng
  static const pureWhite = Color(0xFFFFFFFF); // card, bề mặt nổi
  static const appleBlue = Color(0xFF007AFF); // màu nhấn chính
  static const graphite = Color(0xFF1D1D1F); // chữ, icon chính
  static const softGray = Color(0xFF86868B); // chữ phụ, icon chưa chọn
  static const iceBlue = Color(0xFFDCE8FF); // nhấn phụ, nền được chọn
  static const lightBorder = Color(0xFFE5E5EA); // viền, đường kẻ
}
