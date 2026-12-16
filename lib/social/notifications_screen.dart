import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'post_detail_screen.dart';
import 'profile_screen.dart';
import 'social_models.dart';
import 'social_service.dart';
import 'social_widgets.dart';

/// Takip istekleri + beğeni/yorum/takip bildirimleri.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Profile> _requests = [];
  List<AppNotification> _items = [];
  bool _loading = true;
  String? _error;
  final Set<String> _busy = {};

  SocialService get _svc => context.read<SocialService>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _svc.requests();
      final n = await _svc.notifications();
      if (!mounted) return;
      setState(() {
        _requests = r;
        _items = n.where((x) => x.type != 'follow_request').toList();
        _loading = false;
        _error = null;
      });
      await _svc.markAllRead();
      await _svc.refreshCounts();
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = socialError(e);
        });
      }
    }
  }

  Future<void> _answer(Profile p, bool accept) async {
    setState(() => _busy.add(p.id));
    try {
      if (accept) {
        await _svc.acceptRequest(p.id);
      } else {
        await _svc.removeFollower(p.id);
      }
      await _load();
    } catch (e) {
      if (mounted) snack(context, socialError(e));
    }
    if (mounted) setState(() => _busy.remove(p.id));
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final p = context.pal;
    return Scaffold(
      appBar: AppBar(),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
          children: [
            const PageHeader(title: 'Bildirimler'),
            if (_loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
            if (_error != null) EmptyState(icon: Icons.cloud_off_rounded, title: _error!),
            if (_requests.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                child: Text('Takip istekleri · ${_requests.length}', style: tt.titleMedium),
              ),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (var i = 0; i < _requests.length; i++) ...[
                      if (i > 0) Divider(indent: 72, color: p.border),
                      UserTile(
                        profile: _requests[i],
                        trailing: _busy.contains(_requests[i].id)
                            ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4))
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 36),
                                      padding: const EdgeInsets.symmetric(horizontal: 14),
                                    ),
                                    onPressed: () => _answer(_requests[i], true),
                                    child: const Text('Onayla'),
                                  ),
                                  IconButton(
                                    tooltip: 'Reddet',
                                    onPressed: () => _answer(_requests[i], false),
                                    icon: Icon(Icons.close_rounded, color: p.muted),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            if (!_loading && _error == null && _items.isEmpty && _requests.isEmpty)
              const EmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'Henüz bildirim yok',
                text: 'Biri seni takip ettiğinde, paylaşımını beğendiğinde ya da yorum yaptığında burada görürsün.',
              ),
            for (final n in _items) _NotifTile(n: n),
          ],
        ),
      ),
    );
  }
}

class _NotifTile extends StatelessWidget {
  const _NotifTile({required this.n});
  final AppNotification n;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final p = context.pal;
    final (IconData icon, Color color) = switch (n.type) {
      'like' => (Icons.favorite_rounded, AppColors.red),
      'comment' => (Icons.mode_comment_rounded, AppColors.primary),
      'follow_accepted' => (Icons.how_to_reg_rounded, AppColors.green),
      'save' => (Icons.bookmark_added_rounded, AppColors.amber),
      _ => (Icons.person_add_alt_1_rounded, AppColors.violet),
    };
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      color: n.read ? null : AppColors.primary.withAlpha(p.isDark ? 30 : 12),
      onTap: () async {
        final svc = context.read<SocialService>();
        if (n.postId != null) {
          final post = await svc.post(n.postId!);
          if (post != null && context.mounted) push(context, PostDetailScreen(post: post));
        } else {
          push(context, UserProfileScreen(userId: n.actorId));
        }
      },
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Avatar(name: n.actorUsername, url: n.actorAvatar, size: 44),
              Positioned(
                right: -3,
                bottom: -3,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: p.surface, width: 2)),
                  child: Icon(icon, size: 11, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: n.actorUsername, style: tt.titleSmall),
                TextSpan(text: ' ${n.text}', style: tt.bodyMedium),
                TextSpan(text: '  ${timeAgo(n.createdAt)}', style: tt.bodySmall),
              ]),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
