import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/models/public_profile.dart';
import '../../domain/repositories/search_repository.dart';
import '../viewmodels/search_viewmodel.dart';
import '../widgets/search_result_tile.dart';

/// Màn hình tìm người dùng theo tên hoặc email.
class SearchScreen extends StatefulWidget {
  final SearchRepository repository;

  /// Gọi khi bấm vào một kết quả.
  /// Bước kết bạn sẽ dùng callback này để mở trang hồ sơ / gửi lời mời.
  final ValueChanged<PublicProfile>? onSelected;

  const SearchScreen({super.key, required this.repository, this.onSelected});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final SearchViewModel _viewModel = SearchViewModel(widget.repository);
  final _controller = TextEditingController();

  @override
  void dispose() {
    _viewModel.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    _viewModel.onQueryChanged('');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pearlWhite,
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _viewModel.onQueryChanged,
          decoration: const InputDecoration(
            hintText: 'Tìm theo tên hoặc email',
            border: InputBorder.none,
          ),
        ),
        actions: [
          // Chỉ hiện nút xóa khi ô tìm kiếm có chữ
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, child) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: _clear,
              );
            },
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) {
          return Column(
            children: [
              if (_viewModel.isLoading)
                const LinearProgressIndicator(minHeight: 2),
              Expanded(child: _buildContent()),
            ],
          );
        },
      ),
    );
  }

  Widget _buildContent() {
    final results = _viewModel.results;

    if (results.isNotEmpty) {
      return ListView.separated(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: results.length,
        separatorBuilder: (context, index) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final profile = results[index];
          return SearchResultTile(
            profile: profile,
            onTap: widget.onSelected == null
                ? null
                : () => widget.onSelected!(profile),
          );
        },
      );
    }

    if (_viewModel.errorMessage != null) {
      return _MessageView(text: _viewModel.errorMessage!);
    }
    if (_viewModel.isLoading) return const SizedBox.shrink();

    if (!_viewModel.hasSearched) {
      return const _MessageView(
        text:
            'Nhập ít nhất ${SearchViewModel.minNameLength} ký tự của tên, '
            'hoặc nhập đầy đủ email để tìm.',
      );
    }

    // Không nói rõ vì sao không thấy (không tồn tại / tắt tìm / bị chặn)
    return const _MessageView(text: 'Không tìm thấy người dùng phù hợp');
  }
}

class _MessageView extends StatelessWidget {
  final String text;

  const _MessageView({required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade600),
        ),
      ),
    );
  }
}
