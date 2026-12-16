import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'compose_screen.dart';
import 'leaderboard_screen.dart';
import 'notifications_screen.dart';
import 'social_models.dart';
import 'social_service.dart';
import 'social_widgets.dart';
import 'terms_screen.dart';
import 'user_search_screen.dart';

/// Takip ettiklerinin paylaşımları ve keşfet.
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  String _mode = 'following';
  final Map<String, List<Post>> _posts = {};
  final Map<String, bool> _more = {};
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  String? _loadedFor;

  SocialService get _svc => context.read<SocialService>();

  Future<void> _load() async {
    setState(() {
      _loading = (_posts[_mode] ?? []).isEmpty;
      _error = null;
    });
    try {
      final list = await _svc.feed(_mode);
      if (!mounted) return;
      setState(() {
        _posts[_mode] = list;
        _more[_mode] = list.length >= 15;
        _loading = false;
      });
      _svc.refreshCounts();
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = socialError(e);
        });
      }
    }
  }

  Future<void> _loadMore() async {
    final list = _posts[_mode] ?? [];
    if (_loadingMore || !(_more[_mode] ?? false) || list.isEmpty) return;
    _loadingMore = true;
    try {
      final more = await _svc.feed(_mode, before: list.last.createdAt);
      if (mounted) {
        setState(() {
          list.addAll(more);
          _more[_mode] = more.length >= 15;
        });
      }
    } catch (_) {}
    _loadingMore = false;
  }

  void _setMode(String m) {
    setState(() => _mode = m);
    if (_posts[m] == null) _load();
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.watch<SocialService>();

    if (!svc.signedIn) {
      _loadedFor = null;
      _posts.clear();
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            children: const [
              PageHeader(title: 'Akış'),
              SignInPrompt(
                title: 'TUS arkadaşlarınla bağlan',
                text: 'Takip ettiklerinin paylaştığı tabloları ve notları gör, beğen, yorum yap, '
                    'beğendiklerini tek dokunuşla kendi defterine ekle.',
              ),
            ],
          ),
        ),
      );
    }
    if (svc.needsTerms) {
      return const Scaffold(
        body: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 120),
            child: Column(children: [PageHeader(title: 'Akış'), TermsGate()]),
          ),
        ),
      );
    }
    if (_loadedFor != svc.uid) {
      _loadedFor = svc.uid;
      _posts.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }

    final list = _posts[_mode] ?? [];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.pixels > n.metrics.maxScrollExtent - 800) _loadMore();
              return false;
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: PageHeader(
                    title: 'Akış',
                    actions: [
                      RoundIconButton(Icons.person_search_rounded,
                          tooltip: 'Kişi ara', onTap: () => push(context, const UserSearchScreen())),
                      Badge(
                        isLabelVisible: svc.unread > 0,
                        label: Text('${svc.unread}'),
                        backgroundColor: AppColors.orange,
                        child: RoundIconButton(Icons.notifications_none_rounded, tooltip: 'Bildirimler', onTap: () async {
                          await push2(context, const NotificationsScreen());
                          if (mounted) _load();
                        }),
                      ),
                      RoundIconButton(Icons.add_rounded, filled: true, tooltip: 'Paylaş', onTap: () async {
                        final ok = await Navigator.of(context)
                            .push<bool>(MaterialPageRoute(builder: (_) => const ComposeScreen()));
                        if (ok == true && mounted) {
                          setState(() => _mode = 'following');
                          _load();
                        }
                      }),
                    ],
                  ),
                ),
                if (svc.pendingRequests > 0)
                  AppCard(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    onTap: () async {
                      await push2(context, const NotificationsScreen());
                      if (mounted) _load();
                    },
                    child: Row(
                      children: [
                        const IconBadge(Icons.person_add_alt_1_rounded, color: AppColors.violet, size: 42),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('${svc.pendingRequests} takip isteğin var',
                              style: Theme.of(context).textTheme.titleSmall),
                        ),
                        Icon(Icons.chevron_right_rounded, color: context.pal.muted),
                      ],
                    ),
                  ),
                PillToggle<String>(
                  options: const [
                    ('following', 'Takip ettiklerim', Icons.people_alt_outlined),
                    ('explore', 'Keşfet', Icons.explore_outlined),
                  ],
                  value: _mode,
                  onChanged: _setMode,
                ),
                const SizedBox(height: 10),
                AppCard(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  onTap: () => push(context, const LeaderboardScreen()),
                  child: Row(
                    children: [
                      const IconBadge(Icons.emoji_events_rounded, color: AppColors.amber, size: 36),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Haftalık çalışma sıralaması', style: Theme.of(context).textTheme.titleSmall)),
                      Icon(Icons.chevron_right_rounded, color: context.pal.muted),
                    ],
                  ),
                ),
                if (_loading)
                  const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
                else if (_error != null)
                  EmptyState(icon: Icons.cloud_off_rounded, title: _error!, text: 'Aşağı çekerek yenile')
                else if (list.isEmpty)
                  _mode == 'following'
                      ? Column(
                          children: [
                            const EmptyState(
                              icon: Icons.dynamic_feed_rounded,
                              title: 'Akışın boş',
                              text: 'Arkadaşlarını bulup takip et ya da Keşfet\'te herkese açık paylaşımlara göz at.',
                            ),
                            FilledButton.icon(
                              onPressed: () => push(context, const UserSearchScreen()),
                              icon: const Icon(Icons.person_search_rounded),
                              label: const Text('Kişi ara'),
                            ),
                          ],
                        )
                      : const EmptyState(
                          icon: Icons.explore_outlined,
                          title: 'Henüz herkese açık paylaşım yok',
                          text: 'Herkese açık hesapların paylaşımları burada görünür.',
                        )
                else
                  for (final post in list)
                    PostCard(
                      key: ValueKey(post.id),
                      post: post,
                      onDeleted: () => setState(() => list.remove(post)),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
