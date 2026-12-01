import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/services/image_conversion_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../post/domain/repositories/post_repository.dart';
import '../../../post/presentation/screens/create_post_screen.dart';

/// Tab Camera: chụp ảnh hoặc chọn từ thư viện, rồi sang màn đăng bài.
class CameraScreen extends StatefulWidget {
  final PostRepository postRepository;
  final VoidCallback onPosted;

  const CameraScreen({
    super.key,
    required this.postRepository,
    required this.onPosted,
  });

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  final _picker = ImagePicker();
  final _converter = const ImageConversionService();
  bool _busy = false;

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final picked = await _picker.pickImage(source: source);
      if (picked == null || !mounted) return;

      final jpeg = await _converter.toJpeg(File(picked.path));
      if (!mounted) return;

      final posted = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => CreatePostView(
            postRepository: widget.postRepository,
            initialImage: jpeg,
          ),
        ),
      );
      if (posted == true) widget.onPosted();
    } catch (_) {
      if (mounted) {
        _toast(
          'Không thể mở camera hoặc xử lý ảnh. Hãy kiểm tra quyền truy cập.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 100),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Chụp khoảnh khắc',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                'Chạm vào nút để mở camera',
                style: TextStyle(color: AppColors.softGray),
              ),
              const SizedBox(height: 36),
              GestureDetector(
                onTap: _busy ? null : () => _pick(ImageSource.camera),
                child: GlassContainer(
                  borderRadius: 60,
                  tint: 0.85,
                  child: SizedBox(
                    width: 120,
                    height: 120,
                    child: Center(
                      child: _busy
                          ? const CircularProgressIndicator()
                          : Container(
                              width: 84,
                              height: 84,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.pureWhite,
                                border: Border.all(
                                  color: AppColors.appleBlue,
                                  width: 4,
                                ),
                              ),
                              child: const Icon(
                                Icons.photo_camera_rounded,
                                size: 34,
                                color: AppColors.appleBlue,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              TextButton.icon(
                onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Chọn ảnh từ thư viện'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
