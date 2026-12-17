import 'package:flutter/foundation.dart';

import '../../../../../core/errors/chat_exception.dart';
import '../../../domain/repositories/chat_repository.dart';

/// Mở (tạo hoặc lấy) chat direct với MỘT người, phục vụ nút "Nhắn tin".
///
/// Việc kiểm tra thật (đang là bạn, không chặn nhau) do backend làm khi tạo chat.
/// ViewModel này chỉ giữ trạng thái "đang xử lý" để khóa nút, tránh bấm đúp.
class OpenChatViewModel extends ChangeNotifier {
  OpenChatViewModel(this._repository, {required this.otherUid});

  final ChatRepository _repository;
  final String otherUid;

  bool _disposed = false;

  /// Đang gọi API: khóa nút để không bấm đúp.
  bool isBusy = false;

  /// Thông báo lỗi của lần mở gần nhất. null nếu lần đó thành công.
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

  /// Trả về chatId nếu thành công.
  /// Trả về null nếu thất bại (đã ghi [errorMessage]) hoặc đang xử lý lần trước
  /// (lúc này [errorMessage] là null nên màn hình không cần hiện gì).
  Future<String?> openDirectChat() async {
    if (isBusy) return null;

    isBusy = true;
    errorMessage = null;
    notifyListeners();

    try {
      return await _repository.openDirectChat(otherUid);
    } on ChatException catch (error) {
      errorMessage = error.message;
      return null;
    } catch (_) {
      errorMessage = 'Đã có lỗi xảy ra, vui lòng thử lại';
      return null;
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }
}
