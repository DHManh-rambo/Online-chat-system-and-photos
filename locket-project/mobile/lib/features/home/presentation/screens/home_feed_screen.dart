import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/models/public_profile.dart';
import '../../../../shared/models/user_model.dart';
import '../../../post/domain/entities/post_model.dart';
import '../../../post/domain/repositories/post_repository.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../post/presentation/widgets/post_card.dart';
import '../../../post/presentation/screens/comment_screen.dart';

class HomeFeedScreen extends StatefulWidget {
  final UserModel user;
  final PostRepository postRepository;
  final ProfileRepository profileRepository;
  final Listenable refreshTrigger;
  final VoidCallback onOpenCamera;

  const HomeFeedScreen({
    super.key,
    required this.user,
    required this.postRepository,
    required this.profileRepository,
    required this.refreshTrigger,
    required this.onOpenCamera,
  });

  @override
  State<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends State<HomeFeedScreen> {
  final _scroll = ScrollController();
  final List<PostModel> _posts = [];
  final Map<String, PublicProfile> _profiles = {};

  Object? _lastDoc;
  bool _hasMore = true;
  bool _loading = false;
  bool _firstLoadDone = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    widget.refreshTrigger.addListener(_onTrigger);
    _load(refresh: true);
  }

  @override
  void dispose() {
    widget.refreshTrigger.removeListener(_onTrigger);
    _scroll.dispose();
    super.dispose();
  }

  void _onTrigger() => _load(refresh: true);

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
      _load();
    }
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading) return;
    if (!refresh && !_hasMore) return;

    setState(() {
      _loading = true;
      if (refresh) _error = null;
    });

    try {
      final isFirstPage = refresh || _lastDoc == null;
      final page = await widget.postRepository.fetchFeed(
        startAfter: refresh ? null : _lastDoc,
      );

      // Feed chỉ có bài của NGƯỜI KHÁC, nên trang đầu gộp thêm bài của mình
      var mine = <PostModel>[];
      if (isFirstPage) {
        try {
          mine = (await widget.postRepository.fetchUserPosts(
            widget.user.uid,
            isMine: true,
            limit: 10,
          )).posts;
        } catch (_) {
          // Thiếu index/quyền thì bỏ qua
        }
      }

      final merged =
          <String, PostModel>{
            if (!refresh)
              for (final p in _posts) p.id: p,
            for (final p in [...mine, ...page.posts]) p.id: p,
          }.values.toList()..sort((a, b) {
            final ta = a.createdAt?.millisecondsSinceEpoch ?? 0;
            final tb = b.createdAt?.millisecondsSinceEpoch ?? 0;
            return tb.compareTo(ta);
          });

      await _loadProfiles(merged);
      if (!mounted) return;

      setState(() {
        _posts
          ..clear()
          ..addAll(merged);
        _lastDoc = page.lastDoc;
        _hasMore = page.hasMore;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _errorText(e));
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _firstLoadDone = true;
        });
      }
    }
  }

  Future<void> _loadProfiles(List<PostModel> posts) async {
    final missing = posts
        .map((p) => p.userId)
        .where((id) => id != widget.user.uid && !_profiles.containsKey(id))
        .toSet();
    if (missing.isEmpty) return;
    try {
      _profiles.addAll(await widget.profileRepository.fetchProfiles(missing));
    } catch (_) {}
  }

  String _errorText(Object e) {
    try {
      return (e as dynamic).message as String;
    } catch (_) {
      return 'Không thể tải bài đăng, vui lòng thử lại';
    }
  }

  static T? _try<T>(T? Function() getter) {
    try {
      return getter();
    } catch (_) {
      return null;
    }
  }

  String _nameOf(PostModel p) {
    if (p.userId == widget.user.uid) return widget.user.fullName;
    final d = _profiles[p.userId] as dynamic;
    if (d == null) return 'Người dùng';
    return _try(() => d.fullName as String?) ??
        _try(() => d.displayName as String?) ??
        _try(() => d.name as String?) ??
        'Người dùng';
  }

  String? _avatarOf(PostModel p) {
    if (p.userId == widget.user.uid) return widget.user.avatarUrl;
    final d = _profiles[p.userId] as dynamic;
    if (d == null) return null;
    return _try(() => d.avatarUrl as String?) ??
        _try(() => d.photoURL as String?) ??
        _try(() => d.photoUrl as String?);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;

    return RefreshIndicator(
      color: AppColors.appleBlue,
      onRefresh: () => _load(refresh: true),
      edgeOffset: top,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _topBar(top)),
          ..._content(),
        ],
      ),
    );
  }

  Widget _topBar(double top) {
    final avatar = widget.user.avatarUrl;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, top + 12, 20, 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.iceBlue,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.cloud_rounded,
              size: 20,
              color: AppColors.appleBlue,
            ),
          ),
          const SizedBox(width: 10),
          const Text(
            'Locket',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.iceBlue,
            backgroundImage: avatar != null ? NetworkImage(avatar) : null,
            child: avatar == null
                ? Text(
                    widget.user.initials,
                    style: const TextStyle(
                      color: AppColors.appleBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }

  List<Widget> _content() {
    if (!_firstLoadDone) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    if (_posts.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _error != null ? _errorState() : _emptyState(),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 130),
        sliver: SliverList.separated(
          itemCount: _posts.length + (_loading && _hasMore ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: 16),
          itemBuilder: (context, i) {
            if (i >= _posts.length) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final post = _posts[i];
            return PostCard(
              post: post,
              name: _nameOf(post),
              avatarUrl: _avatarOf(post),
              onReact: (reaction) => _onReact(post, reaction),
              onComment: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CommentScreen(
                      post: post,
                      repository: widget.postRepository,
                      currentUserName:
                          widget.user.fullName, // Đã sửa thành tên thật
                    ),
                  ),
                ).then((_) {
                  // Khi quay lại từ màn hình comment, có thể bạn muốn load lại
                  // commentCount (nếu cần). Tạm thời để trống.
                });
              },
            );
          },
        ),
      ),
    ];
  }

  Future<void> _onReact(PostModel post, ReactionType tapped) async {
    final index = _posts.indexWhere((p) => p.id == post.id);
    if (index < 0) return;

    final oldPost = _posts[index];
    final old = oldPost.myReaction;
    final newReaction = old == tapped ? null : tapped;

    var newCount = oldPost.reactionCount;
    if (old == null && newReaction != null) newCount++;
    if (old != null && newReaction == null) {
      newCount = max(0, newCount - 1);
    }

    final counts = Map<String, int>.from(oldPost.reactionCounts);
    if (old != null) {
      final n = (counts[old.name] ?? 0) - 1;
      if (n <= 0) {
        counts.remove(old.name);
      } else {
        counts[old.name] = n;
      }
    }
    if (newReaction != null) {
      counts[newReaction.name] = (counts[newReaction.name] ?? 0) + 1;
    }

    setState(
      () => _posts[index] = oldPost.copyWith(
        myReaction: newReaction,
        clearMyReaction: newReaction == null,
        reactionCount: newCount,
        reactionCounts: counts,
      ),
    );
    try {
      await widget.postRepository.toggleReaction(post.id, newReaction);
    } catch (e) {
      if (!mounted) return;
      setState(() => _posts[index] = oldPost);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_errorText(e))));
    }
  }

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 100),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              color: AppColors.iceBlue,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.photo_camera_outlined,
              size: 42,
              color: AppColors.appleBlue,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Chưa có bài đăng nào',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          const Text(
            'Chụp khoảnh khắc đầu tiên để bắt đầu nhé.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.softGray),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: widget.onOpenCamera,
            icon: const Icon(Icons.photo_camera_rounded),
            label: const Text('Chụp ảnh đầu tiên'),
          ),
        ],
      ),
    );
  }

  Widget _errorState() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 100),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 48,
            color: AppColors.softGray,
          ),
          const SizedBox(height: 12),
          Text(
            _error ?? 'Đã có lỗi xảy ra',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.softGray),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => _load(refresh: true),
            child: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }
}
