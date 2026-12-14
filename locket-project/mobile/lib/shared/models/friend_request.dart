import 'package:cloud_firestore/cloud_firestore.dart';

/// ID của friendships: hai uid sắp xếp alphabet rồi nối bằng "_".
/// PHẢI khớp với friendshipId() ở backend (services/friend_service.js).
String friendshipId(String uidA, String uidB) {
  return ([uidA, uidB]..sort()).join('_');
}

/// ID của friend_requests: có hướng, "fromUid_toUid".
/// PHẢI khớp với requestId() ở backend.
String friendRequestId(String fromUid, String toUid) => '${fromUid}_$toUid';

/// ID của blocks: có hướng, "blockerUid_blockedUid".
/// PHẢI khớp với blockId() ở backend (services/block_service.js).
String blockId(String blockerUid, String blockedUid) =>
    '${blockerUid}_$blockedUid';

/// Một lời mời kết bạn đang chờ (pending).
class FriendRequest {
  final String id;
  final String fromUid;
  final String toUid;
  final DateTime? createdAt;

  const FriendRequest({
    required this.id,
    required this.fromUid,
    required this.toUid,
    this.createdAt,
  });

  factory FriendRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return FriendRequest(
      id: doc.id,
      fromUid: (data['fromUid'] ?? '') as String,
      toUid: (data['toUid'] ?? '') as String,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Uid của người còn lại trong lời mời, nhìn từ phía [myUid].
  String otherUid(String myUid) => myUid == fromUid ? toUid : fromUid;
}
