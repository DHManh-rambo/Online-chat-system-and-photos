import '../../domain/entities/chat_model.dart';
import '../../domain/entities/message_page.dart';
import '../../domain/repositories/chat_repository.dart';
import '../datasources/chat_service.dart';

class ChatRepositoryImpl implements ChatRepository {
  final ChatService _service;

  ChatRepositoryImpl(this._service);

  @override
  Future<String> openDirectChat(String otherUid) =>
      _service.openDirectChat(otherUid);

  @override
  Future<void> sendTextMessage({
    required String chatId,
    required String senderUid,
    required String text,
  }) => _service.sendTextMessage(
    chatId: chatId,
    senderUid: senderUid,
    text: text,
  );

  @override
  Stream<List<ChatModel>> watchMyChats(String myUid) =>
      _service.watchMyChats(myUid);

  @override
  Stream<ChatModel?> watchChat(String chatId) => _service.watchChat(chatId);

  @override
  Stream<MessagePage> watchLatestMessages(
    String chatId, {
    required int limit,
  }) => _service.watchLatestMessages(chatId, limit: limit);

  @override
  Future<MessagePage> loadOlderMessages(
    String chatId, {
    required Object? startAfter,
    required int limit,
  }) =>
      _service.loadOlderMessages(chatId, startAfter: startAfter, limit: limit);
}
