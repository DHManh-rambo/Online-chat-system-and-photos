/// Thông tin công khai của một người dùng (backend /api/profiles).
/// Không có email, SĐT, ngày sinh.
class PublicProfile {
  final String uid;
  final String fullName;
  final String? avatarUrl;

  const PublicProfile({
    required this.uid,
    required this.fullName,
    this.avatarUrl,
  });

  String get initials {
    final name = fullName.trim();
    if (name.isEmpty) return '?';
    final lastWord = name.split(RegExp(r'\s+')).last;
    return lastWord.substring(0, 1).toUpperCase();
  }

  factory PublicProfile.fromMap(Map<String, dynamic> map) {
    return PublicProfile(
      uid: (map['uid'] ?? '') as String,
      fullName: (map['fullName'] ?? '') as String,
      avatarUrl: map['avatarUrl'] as String?,
    );
  }
}
