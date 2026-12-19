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
import 'share_card.dart';
import 'profile_screen.dart';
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
  List<LivePerson> _live = [];

  SocialService get _svc => context.read<SocialService>();

  Future<void> _load() async {
    setState(() {
      _loading = (_posts[_mode] ?? []).isEmpty;
      _error = null;
    });
    try {
      final list = await _svc.feed(_mode, limit: _mode == 'top' ? 30 : 15);
      List<LivePerson> live = _live;
      try {
        live = await _svc.studyingNow();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _posts[_mode] = list;
        _more[_mode] = _mode != 'top' && list.length >= 15;
        _live = live.where((x) => x.userId != _svc.uid).toList();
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
              PageHeader(title: 'Topluluk'),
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
            child: Column(children: [PageHeader(title: 'Topluluk'), TermsGate()]),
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
                    title: 'Topluluk',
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
                      Tooltip(
                        message: 'Profilim',
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => push(context, UserProfileScreen(userId: svc.uid!)),
                          child: Avatar(name: svc.me!.username, url: svc.me!.avatarUrl, size: 44),
                        ),
                      ),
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
                if (_live.isNotEmpty) _LiveStrip(people: _live),
                PillToggle<String>(
                  options: const [
                    ('following', 'Takip', Icons.people_alt_outlined),
                    ('explore', 'Keşfet', Icons.explore_outlined),
                    ('top', 'Öne çıkan', Icons.local_fire_department_outlined),
                  ],
                  value: _mode,
                  onChanged: _setMode,
                ),
                const SizedBox(height: 10),
                if (_mode == 'top')
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                    child: Text('Bu hafta defterlere en çok eklenen, herkese açık paylaşımlar',
                        style: Theme.of(context).textTheme.bodySmall),
                  ),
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
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () => push(context, const UserSearchScreen()),
                                    icon: const Icon(Icons.person_search_rounded),
                                    label: const Text('Kişi ara'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54)),
                                    onPressed: () => shareInvite(context),
                                    icon: const Icon(Icons.person_add_alt_1_rounded),
                                    label: const Text('Davet et'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        )
                      : EmptyState(
                          icon: _mode == 'top' ? Icons.local_fire_department_outlined : Icons.explore_outlined,
                          title: _mode == 'top' ? 'Bu hafta öne çıkan yok' : 'Henüz herkese açık paylaşım yok',
                          text: _mode == 'top'
                              ? 'Defterlere eklenen ve beğenilen herkese açık paylaşımlar burada sıralanır.'
                              : 'Herkese açık hesapların paylaşımları burada görünür.',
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

/// "Şu an odakta" arkadaşlar şeridi.
class _LiveStrip extends StatelessWidget {
  const _LiveStrip({required this.people});
  final List<LivePerson> people;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final p = context.pal;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.green, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text('Şu an odakta · ${people.length}', style: tt.titleSmall),
          ]),
          const SizedBox(height: 10),
          SizedBox(
            height: 86,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: people.length,
              separatorBuilder: (_, __) => const SizedBox(width: 14),
              itemBuilder: (context, i) {
                final x = people[i];
                final mins = DateTime.now().difference(x.since).inMinutes;
                return GestureDetector(
                  onTap: () => push(context, UserProfileScreen(userId: x.userId)),
                  child: SizedBox(
                    width: 70,
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2.5),
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.green),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(shape: BoxShape.circle, color: p.surface),
                            child: Avatar(name: x.displayName, url: x.avatarUrl, size: 42),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(x.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.labelMedium?.copyWith(fontSize: 11.5, color: p.text)),
                        Text('${x.subject.isEmpty ? 'Genel' : x.subject} · $mins dk',
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySmall?.copyWith(fontSize: 10.5)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
