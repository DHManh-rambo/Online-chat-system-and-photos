import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/entities/message_model.dart';

/// Ô nhập tin nhắn + nút gửi ở đáy phòng chat.
/// Khi chat bị khóa ([lockedMessage] khác null) thì thay bằng một dòng thông báo.
class MessageInputBar extends StatefulWidget {
  /// Gửi nội dung. Trả về thông báo lỗi nếu thất bại, null nếu ổn.
  /// Việc HIỆN lỗi cho người dùng do bên truyền vào xử lý.
  final Future<String?> Function(String text) onSend;

  final String? lockedMessage;

  const MessageInputBar({super.key, required this.onSend, this.lockedMessage});

  @override
  State<MessageInputBar> createState() => _MessageInputBarState();
}

class _MessageInputBarState extends State<MessageInputBar> {
  static const _maxVisibleLines = 5;

  final _controller = TextEditingController();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final hasText = _controller.text.trim().isNotEmpty;
    if (hasText != _hasText) setState(() => _hasText = hasText);
  }

  /// Xóa ô nhập NGAY khi bấm gửi (không chờ server): lúc mất mạng, tin nằm trong
  /// hàng chờ và việc gửi chưa hoàn thành. Nếu gửi lỗi thì trả lại nội dung để khỏi mất chữ.
  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    _controller.clear();
    final errorMessage = await widget.onSend(text);

    final shouldRestoreText =
        errorMessage != null && mounted && _controller.text.isEmpty;
    if (shouldRestoreText) {
      _controller.text = text;
      _controller.selection = TextSelection.collapsed(offset: text.length);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockedMessage = widget.lockedMessage;

    return Container(
      color: AppColors.pearlWhite,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: lockedMessage == null
              ? _buildInputRow()
              : _buildLockedNotice(lockedMessage),
        ),
      ),
    );
  }

  Widget _buildInputRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            minLines: 1,
            maxLines: _maxVisibleLines,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [
              LengthLimitingTextInputFormatter(MessageModel.maxTextLength),
            ],
            decoration: const InputDecoration(
              hintText: 'Nhắn tin...',
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          tooltip: 'Gửi',
          style: IconButton.styleFrom(backgroundColor: AppColors.appleBlue),
          onPressed: _hasText ? _send : null,
          icon: const Icon(Icons.send_rounded),
        ),
      ],
    );
  }

  Widget _buildLockedNotice(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.softGray),
      ),
    );
  }
}
