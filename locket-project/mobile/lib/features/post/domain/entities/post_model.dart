import 'package:cloud_firestore/cloud_firestore.dart';

enum PostVisibility {
  public,
  friends,
  private;

  String get value => name;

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
  final Map<String, int> reactionCounts;
  final ReactionType? myReaction;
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
    this.reactionCounts = const {},
    this.myReaction,
    this.isDeleted = false,
  });

  bool isOwnedBy(String uid) => userId == uid;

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
      reactionCounts: _toIntMap(map['reactionCounts']),
      isDeleted: (map['isDeleted'] ?? false) as bool,
    );
  }

  factory PostModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return PostModel.fromMap(doc.data() ?? const {}, id: doc.id);
  }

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
      //'reactionCounts': <String, int>{}, ko động vào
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
    ReactionType? myReaction,
    bool clearMyReaction = false,
    int? reactionCount,
    Map<String, int>? reactionCounts,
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
      reactionCount: reactionCount ?? this.reactionCount,
      reactionCounts: reactionCounts ?? this.reactionCounts,
      myReaction: clearMyReaction ? null : (myReaction ?? this.myReaction),
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  /// Trả về bản sao của bài sau khi người xem đổi cảm xúc sang [newReaction]
  /// (null = bỏ cảm xúc). Dùng để cập nhật giao diện ngay, không chờ server.
  PostModel withReaction(ReactionType? newReaction) {
    final oldReaction = myReaction;

    // Tổng số cảm xúc: thêm mới +1, bỏ đi -1, đổi loại thì giữ nguyên
    var newTotal = reactionCount;
    if (oldReaction == null && newReaction != null) newTotal++;
    if (oldReaction != null && newReaction == null) {
      newTotal = newTotal > 0 ? newTotal - 1 : 0;
    }

    // Số lượng theo từng loại: trừ loại cũ, cộng loại mới
    final newCounts = Map<String, int>.from(reactionCounts);
    if (oldReaction != null) {
      final remaining = (newCounts[oldReaction.name] ?? 0) - 1;
      if (remaining <= 0) {
        newCounts.remove(oldReaction.name);
      } else {
        newCounts[oldReaction.name] = remaining;
      }
    }
    if (newReaction != null) {
      newCounts[newReaction.name] = (newCounts[newReaction.name] ?? 0) + 1;
    }

    return copyWith(
      myReaction: newReaction,
      clearMyReaction: newReaction == null,
      reactionCount: newTotal,
      reactionCounts: newCounts,
    );
  }

  static int _toInt(dynamic value) => value is num ? value.toInt() : 0;

  static Map<String, int> _toIntMap(dynamic v) {
    if (v is! Map) return const {};
    return {
      for (final e in v.entries)
        if (e.value is num && (e.value as num) > 0)
          e.key.toString(): (e.value as num).toInt(),
    };
  }

  List<ReactionType> get topReactions {
    final list =
        reactionCounts.entries
            .map((e) => MapEntry(ReactionType.fromName(e.key), e.value))
            .where((e) => e.key != null)
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return list.take(3).map((e) => e.key!).toList();
  }

  static DateTime? _toDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}

enum ReactionType {
  like,
  haha,
  sad,
  angry,
  wow;

  static ReactionType? fromName(String? name) {
    for (final r in values) {
      if (r.name == name) return r;
    }
    return null;
  }

  String get emoji {
    switch (this) {
      case ReactionType.like:
        return '❤️';
      case ReactionType.haha:
        return '😂';
      case ReactionType.sad:
        return '😢';
      case ReactionType.angry:
        return '😡';
      case ReactionType.wow:
        return '😮';
    }
  }
}
