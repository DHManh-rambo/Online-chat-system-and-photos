import 'package:flutter/material.dart';

import '../../domain/repositories/profile_repository.dart';

/// Công tắc bật/tắt việc người khác tìm thấy mình (theo tên và email).
class AllowSearchTile extends StatefulWidget {
  final String uid;
  final ProfileRepository repository;

  const AllowSearchTile({
    super.key,
    required this.uid,
    required this.repository,
  });

  @override
  State<AllowSearchTile> createState() => _AllowSearchTileState();
}

class _AllowSearchTileState extends State<AllowSearchTile> {
  bool _value = true;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profiles = await widget.repository.fetchProfiles([widget.uid]);
      if (!mounted) return;
      setState(() {
        _value = profiles[widget.uid]?.allowSearch ?? true;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _onChanged(bool newValue) async {
    if (_isSaving) return;

    final oldValue = _value;
    setState(() {
      _value = newValue;
      _isSaving = true;
    });

    try {
      await widget.repository.setAllowSearch(widget.uid, newValue);
    } catch (_) {
      if (!mounted) return;
      // Lưu lỗi thì trả công tắc về trạng thái cũ
      setState(() => _value = oldValue);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể lưu cài đặt, vui lòng thử lại'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      value: _value,
      onChanged: (_isLoading || _isSaving) ? null : _onChanged,
      title: const Text('Cho phép người khác tìm thấy tôi'),
      subtitle: const Text('Áp dụng khi tìm bằng tên hoặc email'),
    );
  }
}
