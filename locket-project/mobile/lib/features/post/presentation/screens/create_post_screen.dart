import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/services/image_conversion_service.dart';
import '../../domain/entities/post_model.dart';
import '../../domain/repositories/post_repository.dart';
import '../viewmodels/post_viewmodel.dart';

class CreatePostView extends StatefulWidget {
  final PostRepository postRepository;

  /// Ảnh đã chụp/chọn sẵn từ tab Camera (có thể null).
  final File? initialImage;

  const CreatePostView({
    super.key,
    required this.postRepository,
    this.initialImage,
  });

  @override
  State<CreatePostView> createState() => _CreatePostViewState();
}

class _CreatePostViewState extends State<CreatePostView> {
  static const _maxCaption = 300;

  late final PostViewModel viewModel;
  final captionController = TextEditingController();
  final _picker = ImagePicker();
  final _imageConverter = const ImageConversionService();

  File? _image;
  bool _isPreparingImage = false;
  PostVisibility _visibility = PostVisibility.public;

  @override
  void initState() {
    super.initState();
    viewModel = PostViewModel(widget.postRepository);
    _image = widget.initialImage;
  }

  @override
  void dispose() {
    captionController.dispose();
    viewModel.dispose();
    super.dispose();
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pickImage() async {
    if (_isPreparingImage || viewModel.isSubmitting) return;

    setState(() => _isPreparingImage = true);
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;

      final jpeg = await _imageConverter.toJpeg(File(picked.path));
      if (mounted) setState(() => _image = jpeg);
    } catch (_) {
      if (mounted) {
        _toast(
          'Không thể chuyển ảnh sang JPG. Hãy thử JPG/PNG hoặc lưu lại ảnh rồi chọn lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _isPreparingImage = false);
    }
  }

  Future<void> _submit() async {
    final image = _image;
    if (image == null) {
      _toast('Vui lòng chọn ảnh');
      return;
    }

    final success = await viewModel.createPost(
      image: image,
      caption: captionController.text,
      visibility: _visibility,
    );
    if (!mounted) return;

    if (success) {
      _toast('Đã đăng ảnh');
      Navigator.of(context).pop(true); // true = đã đăng, để màn trước làm mới
    } else {
      _toast(viewModel.errorMessage ?? 'Đăng ảnh thất bại');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: viewModel,
      builder: (context, child) {
        final busy = viewModel.isSubmitting || _isPreparingImage;

        return PopScope(
          canPop: !busy, // đang upload thì không cho thoát
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Đăng ảnh'),
              actions: [
                TextButton(
                  onPressed: busy ? null : _submit,
                  child: const Text('Đăng'),
                ),
              ],
            ),
            body: Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildPreview(busy),
                      const SizedBox(height: 16),
                      TextField(
                        controller: captionController,
                        enabled: !busy,
                        maxLength: _maxCaption,
                        maxLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Mô tả (không bắt buộc)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<PostVisibility>(
                        initialValue: _visibility,
                        decoration: const InputDecoration(
                          labelText: 'Ai có thể xem',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          // 'friends' sẽ được bật khi làm xong tính năng bạn bè.
                          for (final v in PostVisibility.values)
                            if (v != PostVisibility.friends)
                              DropdownMenuItem(value: v, child: Text(v.label)),
                        ],
                        onChanged: busy
                            ? null
                            : (v) {
                                if (v != null) setState(() => _visibility = v);
                              },
                      ),
                    ],
                  ),
                ),
                if (busy)
                  Positioned.fill(
                    child: ColoredBox(
                      color: Colors.black45,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(
                              color: Colors.white,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _isPreparingImage
                                  ? 'Đang chuẩn bị ảnh...'
                                  : 'Đang đăng ảnh...',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPreview(bool busy) {
    final image = _image;

    if (image == null) {
      return InkWell(
        onTap: _pickImage,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 280,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade400),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_photo_alternate_outlined, size: 56),
                SizedBox(height: 8),
                Text('Chọn ảnh từ thư viện'),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: Image.file(image, fit: BoxFit.contain),
          ),
        ),
        TextButton.icon(
          onPressed: busy ? null : _pickImage,
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Chọn ảnh khác'),
        ),
      ],
    );
  }
}
