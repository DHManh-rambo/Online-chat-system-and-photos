import '../../../../shared/models/friend_request.dart';
import '../../domain/repositories/friend_repository.dart';
import '../datasources/friend_service.dart';

class FriendRepositoryImpl implements FriendRepository {
  final FriendService _service;

  FriendRepositoryImpl(this._service);

  @override
  Future<bool> sendRequest(String toUid) => _service.sendRequest(toUid);

  @override
  Future<void> acceptRequest(String requestId) =>
      _service.acceptRequest(requestId);

  @override
  Future<void> declineRequest(String requestId) =>
      _service.declineRequest(requestId);

  @override
  Future<void> cancelRequest(String requestId) =>
      _service.cancelRequest(requestId);

  @override
  Future<void> unfriend(String otherUid) => _service.unfriend(otherUid);

  @override
  Stream<List<String>> watchFriendUids(String myUid) =>
      _service.watchFriendUids(myUid);

  @override
  Stream<List<FriendRequest>> watchIncoming(String myUid) =>
      _service.watchIncoming(myUid);

  @override
  Stream<List<FriendRequest>> watchOutgoing(String myUid) =>
      _service.watchOutgoing(myUid);

  @override
  Stream<bool> watchIsFriend(String myUid, String otherUid) =>
      _service.watchIsFriend(myUid, otherUid);

  @override
  Stream<String?> watchRequestStatus(String fromUid, String toUid) =>
      _service.watchRequestStatus(fromUid, toUid);
  @override
  Future<void> blockUser(String targetUid) => _service.blockUser(targetUid);

  @override
  Future<void> unblockUser(String targetUid) => _service.unblockUser(targetUid);

  @override
  Future<Set<String>> fetchHiddenUids() => _service.fetchHiddenUids();

  @override
  Stream<List<String>> watchBlockedUids(String myUid) =>
      _service.watchBlockedUids(myUid);

  @override
  Stream<bool> watchIsBlockedByMe(String myUid, String otherUid) =>
      _service.watchIsBlockedByMe(myUid, otherUid);
}
