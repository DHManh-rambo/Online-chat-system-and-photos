import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/errors/post_exception.dart';
import '../../domain/entities/post_model.dart';
import '../../domain/repositories/post_repository.dart';

class PostViewModel extends ChangeNotifier {
  final PostRepository _repository;

  PostViewModel(this._repository);

  bool _disposed = false;

  bool isSubmitting = false;
  String? errorMessage;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Đăng ảnh. Trả về true nếu thành công, false nếu lỗi (xem [errorMessage]).
  Future<bool> createPost({
    required File image,
    required String caption,
    required PostVisibility visibility,
  }) async {
    if (isSubmitting) return false; // chặn bấm đúp

    isSubmitting = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _repository.createPost(
        image: image,
        caption: caption.trim(),
        visibility: visibility,
      );
      return true;
    } on PostException catch (e) {
      errorMessage = e.message;
      return false;
    } catch (_) {
      errorMessage = 'Đã có lỗi xảy ra, vui lòng thử lại';
      return false;
    } finally {
      isSubmitting = false;
      notifyListeners();
    }
  }
}
