/// Chuẩn hóa chuỗi để so khớp khi tìm kiếm.
/// Ví dụ: "Nguyễn  Đức Anh" -> "nguyen duc anh"
///
/// PHẢI cho kết quả giống hệt `utils/text_normalizer.js` của backend.

// Mỗi chữ cái gốc kèm các biến thể có dấu của nó.
const _vietnameseGroups = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};

// Bảng tra ngược: ký tự có dấu -> chữ gốc
final Map<String, String> _accentMap = {
  for (final entry in _vietnameseGroups.entries)
    for (final rune in entry.value.runes) String.fromCharCode(rune): entry.key,
};

// Dấu rời (khi bàn phím gõ dạng tổ hợp thay vì ký tự dựng sẵn)
final RegExp _combiningMarks = RegExp(r'[\u0300-\u036f]');
final RegExp _manySpaces = RegExp(r'\s+');

String normalizeText(String? value) {
  final lower = (value ?? '').toLowerCase().replaceAll(_combiningMarks, '');

  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_accentMap[char] ?? char);
  }

  return buffer.toString().replaceAll(_manySpaces, ' ').trim();
}
