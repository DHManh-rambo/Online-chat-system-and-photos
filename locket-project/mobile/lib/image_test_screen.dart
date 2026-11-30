import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class ImageTestScreen extends StatefulWidget {
  const ImageTestScreen({super.key});

  @override
  State<ImageTestScreen> createState() => _ImageTestScreenState();
}

class _ImageTestScreenState extends State<ImageTestScreen> {
  final ImagePicker _picker = ImagePicker();

  XFile? _image;
  String _message = 'Chưa có ảnh được chọn';

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 85,
      );

      if (!mounted) return;

      if (image == null) {
        setState(() {
          _message = 'Bạn đã hủy chọn ảnh';
        });
        return;
      }

      setState(() {
        _image = image;
        _message = 'Đã lấy ảnh thành công!';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _message = 'Lỗi: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kiểm tra hình ảnh Locket')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: _image != null
                    ? Image.file(File(_image!.path), fit: BoxFit.contain)
                    : const Icon(Icons.image, size: 120, color: Colors.grey),
              ),
            ),

            Text(_message),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _pickImage(ImageSource.camera),
                icon: const Icon(Icons.camera_alt),
                label: const Text('Chụp ảnh'),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _pickImage(ImageSource.gallery),
                icon: const Icon(Icons.photo_library),
                label: const Text('Chọn ảnh từ thư viện'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
