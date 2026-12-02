import 'package:cloud_firestore/cloud_firestore.dart';

enum PostVisibility {
  public,
  friends,
  private;

  String get value => name;

  /// Giá trị lạ -> private cho an toàn (giống cách UserStatus xử lý).
  static PostVisibility fromString(String? value) {
    switch (value) {
      case 'public':
        return PostVisibility.public;
      case 'friends':
        return PostVisibility.friends;
      default:
        return PostVisibility.private;
    }
  }

  String get label {
    switch (this) {
      case PostVisibility.public:
        return 'Công khai';
      case PostVisibility.friends:
        return 'Bạn bè';
      case PostVisibility.private:
        return 'Chỉ mình tôi';
    }
  }
}

/// Bài đăng ảnh. Đọc và tạo/sửa caption qua Firestore; xóa qua backend.
class PostModel {
  final String id;
  final String userId;
  final String imageUrl;
  final String imagePublicId;
  final int width;
  final int height;
  final String caption;
  final PostVisibility visibility;
  final List<String> viewerIds;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int commentCount;
  final int reactionCount;
  final bool isDeleted;

  const PostModel({
    required this.id,
    required this.userId,
    required this.imageUrl,
    this.imagePublicId = '',
    this.width = 0,
    this.height = 0,
    this.caption = '',
    this.visibility = PostVisibility.public,
    this.viewerIds = const [],
    this.createdAt,
    this.updatedAt,
    this.commentCount = 0,
    this.reactionCount = 0,
    this.isDeleted = false,
  });

  bool isOwnedBy(String uid) => userId == uid;

  /// Tỉ lệ rộng/cao để giữ chỗ khi ảnh chưa tải xong. Mặc định 1:1.
  double get aspectRatio => (width > 0 && height > 0) ? width / height : 1.0;

  factory PostModel.fromMap(Map<String, dynamic> map, {required String id}) {
    return PostModel(
      id: id,
      userId: (map['userId'] ?? '') as String,
      imageUrl: (map['imageUrl'] ?? '') as String,
      imagePublicId: (map['imagePublicId'] ?? '') as String,
      width: _toInt(map['width']),
      height: _toInt(map['height']),
      caption: (map['caption'] ?? '') as String,
      visibility: PostVisibility.fromString(map['visibility'] as String?),
      viewerIds: List<String>.from(map['viewerIds'] ?? const []),
      createdAt: _toDate(map['createdAt']),
      updatedAt: _toDate(map['updatedAt']),
      commentCount: _toInt(map['commentCount']),
      reactionCount: _toInt(map['reactionCount']),
      isDeleted: (map['isDeleted'] ?? false) as bool,
    );
  }

  factory PostModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return PostModel.fromMap(doc.data() ?? const {}, id: doc.id);
  }

  /// Dữ liệu ghi lên Firestore khi tạo bài. Khớp đúng `allow create` trong rules.
  static Map<String, dynamic> buildCreateMap({
    required String userId,
    required String imageUrl,
    required String imagePublicId,
    required int width,
    required int height,
    required String caption,
    required PostVisibility visibility,
  }) {
    return {
      'userId': userId,
      'imageUrl': imageUrl,
      'imagePublicId': imagePublicId,
      'width': width,
      'height': height,
      'caption': caption,
      'visibility': visibility.value,
      'viewerIds': <String>[],
      'commentCount': 0,
      'reactionCount': 0,
      'isDeleted': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  PostModel copyWith({
    String? caption,
    PostVisibility? visibility,
    DateTime? updatedAt,
    bool? isDeleted,
  }) {
    return PostModel(
      id: id,
      userId: userId,
      imageUrl: imageUrl,
      imagePublicId: imagePublicId,
      width: width,
      height: height,
      caption: caption ?? this.caption,
      visibility: visibility ?? this.visibility,
      viewerIds: viewerIds,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      commentCount: commentCount,
      reactionCount: reactionCount,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  static int _toInt(dynamic value) => value is num ? value.toInt() : 0;

  static DateTime? _toDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
