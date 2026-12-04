import 'package:cloud_firestore/cloud_firestore.dart';

/// Thông tin công khai (collection public_profiles). Không có email, SĐT, ngày sinh.
class PublicProfile {
  final String uid;
  final String fullName;
  final String? avatarUrl;

  /// Cho phép người khác tìm thấy mình. Thiếu trường nghĩa là cho phép.
  final bool allowSearch;

  const PublicProfile({
    required this.uid,
    required this.fullName,
    this.avatarUrl,
    this.allowSearch = true,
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
      allowSearch: (map['allowSearch'] as bool?) ?? true,
    );
  }

  factory PublicProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return PublicProfile(
      uid: doc.id,
      fullName: (data['fullName'] ?? '') as String,
      avatarUrl: data['avatarUrl'] as String?,
      allowSearch: (data['allowSearch'] as bool?) ?? true,
    );
  }
}
