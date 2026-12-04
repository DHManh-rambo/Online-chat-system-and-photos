import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/errors/search_exception.dart';
import '../../../../core/utils/text_normalizer.dart';
import '../../../../shared/models/public_profile.dart';
import '../../domain/repositories/search_repository.dart';

class SearchViewModel extends ChangeNotifier {
  final SearchRepository _repository;

  SearchViewModel(this._repository);

  /// Chờ người dùng ngừng gõ rồi mới gọi API (tiết kiệm lượt, tránh bị giới hạn).
  static const _debounceDuration = Duration(milliseconds: 400);

  /// Tên phải có ít nhất ngần này ký tự (khớp backend).
  static const minNameLength = 3;

  static final _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  Timer? _debounce;

  /// Mỗi lần gõ phím hoặc gọi API tăng một đơn vị.
  /// Kết quả trả về của lượt cũ sẽ bị bỏ qua, tránh hiện kết quả lỗi thời.
  int _requestId = 0;
  bool _disposed = false;

  List<PublicProfile> results = const [];
  bool isLoading = false;

  /// Đã có ít nhất một lượt tìm hoàn tất cho từ khóa hiện tại.
  bool hasSearched = false;
  String? errorMessage;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    super.dispose();
  }

  /// Gọi mỗi khi nội dung ô tìm kiếm thay đổi.
  void onQueryChanged(String rawQuery) {
    _debounce?.cancel();
    _requestId++; // hủy mọi lượt đang chạy

    final query = rawQuery.trim();

    if (!_isSearchable(query)) {
      results = const [];
      isLoading = false;
      hasSearched = false;
      errorMessage = null;
      notifyListeners();
      return;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    _debounce = Timer(_debounceDuration, () => _search(query));
  }

  /// Có "@" thì phải là email đầy đủ, không thì tên phải đủ độ dài tối thiểu.
  bool _isSearchable(String query) {
    if (query.contains('@')) return _emailRegex.hasMatch(query);
    return normalizeText(query).length >= minNameLength;
  }

  Future<void> _search(String query) async {
    final requestId = ++_requestId;

    try {
      final found = await _repository.searchUsers(query);
      if (requestId != _requestId) return;

      results = found;
      errorMessage = null;
      hasSearched = true;
    } on SearchException catch (e) {
      if (requestId != _requestId) return;
      results = const [];
      errorMessage = e.message;
    } catch (_) {
      if (requestId != _requestId) return;
      results = const [];
      errorMessage = 'Đã có lỗi xảy ra, vui lòng thử lại';
    } finally {
      if (requestId == _requestId) {
        isLoading = false;
        notifyListeners();
      }
    }
  }
}
