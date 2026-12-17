/// Định dạng thời gian hiển thị trong chat. Tự viết để không phải thêm package intl.
/// Thời gian từ Firestore đã được đổi sang giờ máy (DateTime local).
abstract final class ChatTimeFormatter {
  static bool isSameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  /// Giờ trong ngày, ví dụ "14:05". Dùng cho từng tin nhắn.
  static String clock(DateTime time) {
    return '${_twoDigits(time.hour)}:${_twoDigits(time.minute)}';
  }

  /// Tiêu đề ngăn cách các ngày trong phòng chat: "Hôm nay", "Hôm qua" hoặc "05/12/2026".
  static String dayHeader(DateTime time, {DateTime? now}) {
    final today = now ?? DateTime.now();
    if (isSameDay(time, today)) return 'Hôm nay';
    if (isSameDay(time, _yesterdayOf(today))) return 'Hôm qua';
    return _fullDate(time);
  }

  /// Nhãn thời gian ở mỗi dòng của danh sách chat.
  /// Hôm nay: "14:05". Hôm qua: "Hôm qua". Cùng năm: "05/12". Khác năm: "05/12/2025".
  static String listLabel(DateTime time, {DateTime? now}) {
    final today = now ?? DateTime.now();
    if (isSameDay(time, today)) return clock(time);
    if (isSameDay(time, _yesterdayOf(today))) return 'Hôm qua';
    if (time.year == today.year) {
      return '${_twoDigits(time.day)}/${_twoDigits(time.month)}';
    }
    return _fullDate(time);
  }

  static DateTime _yesterdayOf(DateTime today) {
    return today.subtract(const Duration(days: 1));
  }

  static String _fullDate(DateTime time) {
    return '${_twoDigits(time.day)}/${_twoDigits(time.month)}/${time.year}';
  }

  static String _twoDigits(int value) => value.toString().padLeft(2, '0');
}
