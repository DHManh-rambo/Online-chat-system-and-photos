import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/entities/message_model.dart';
import '../utils/chat_time_formatter.dart';

/// Một tin nhắn trong phòng chat. Tin của mình nằm bên phải (xanh),
/// tin của người kia nằm bên trái (trắng). Tin hệ thống nằm giữa.
class MessageBubble extends StatelessWidget {
  static const _maxWidthFraction = 0.75;
  static const _imageWidth = 220.0;
  static const _deletedMessageText =
      'Tin nhắn bị xóa vì tài khoản không còn tồn tại';

  final MessageModel message;
  final bool isMine;

  const MessageBubble({super.key, required this.message, required this.isMine});

  @override
  Widget build(BuildContext context) {
    if (message.type == MessageType.system) {
      return _SystemMessage(text: message.text ?? '');
    }

    final maxBubbleWidth = MediaQuery.sizeOf(context).width * _maxWidthFraction;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxBubbleWidth),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isMine ? AppColors.appleBlue : AppColors.pureWhite,
            border: isMine ? null : Border.all(color: AppColors.lightBorder),
            borderRadius: _bubbleRadius,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildContent(),
                const SizedBox(height: 4),
                _buildFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Góc dưới phía người gửi nhọn hơn để tạo hình "đuôi" bong bóng.
  BorderRadius get _bubbleRadius {
    const roundedCorner = Radius.circular(18);
    const sharpCorner = Radius.circular(4);

    return BorderRadius.only(
      topLeft: roundedCorner,
      topRight: roundedCorner,
      bottomLeft: isMine ? roundedCorner : sharpCorner,
      bottomRight: isMine ? sharpCorner : roundedCorner,
    );
  }

  Color get _textColor => isMine ? Colors.white : AppColors.graphite;

  Color get _secondaryTextColor => isMine ? Colors.white70 : AppColors.softGray;

  Widget _buildContent() {
    switch (message.type) {
      case MessageType.deleted:
        return Text(
          _deletedMessageText,
          style: TextStyle(
            color: _secondaryTextColor,
            fontStyle: FontStyle.italic,
          ),
        );

      case MessageType.image:
        return _buildImage();

      case MessageType.text:
      case MessageType.system:
        return Text(
          message.text ?? '',
          style: TextStyle(color: _textColor, fontSize: 16),
        );
    }
  }

  Widget _buildImage() {
    final imageUrl = message.imageUrl;
    if (imageUrl == null || imageUrl.isEmpty) {
      return Text(
        'Ảnh không khả dụng',
        style: TextStyle(color: _secondaryTextColor),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: CachedNetworkImage(
        imageUrl: imageUrl,
        width: _imageWidth,
        fit: BoxFit.cover,
        placeholder: (context, url) => const SizedBox(
          width: _imageWidth,
          height: _imageWidth,
          child: Center(child: CircularProgressIndicator()),
        ),
        errorWidget: (context, url, error) => const SizedBox(
          width: _imageWidth,
          height: 80,
          child: Center(child: Icon(Icons.broken_image_outlined)),
        ),
      ),
    );
  }

  /// Giờ gửi. Tin của mình chưa được server xác nhận thì hiện biểu tượng đồng hồ.
  Widget _buildFooter() {
    if (isMine && message.isPending) {
      return const Icon(
        Icons.schedule_rounded,
        size: 12,
        color: Colors.white70,
      );
    }

    final sentAt = message.createdAt;
    if (sentAt == null) return const SizedBox.shrink();

    return Text(
      ChatTimeFormatter.clock(sentAt),
      style: TextStyle(fontSize: 11, color: _secondaryTextColor),
    );
  }
}

/// Tin hệ thống (ví dụ "A đã thêm B" ở chat nhóm): chữ nhỏ, nằm giữa.
class _SystemMessage extends StatelessWidget {
  final String text;

  const _SystemMessage({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: AppColors.softGray),
      ),
    );
  }
}
