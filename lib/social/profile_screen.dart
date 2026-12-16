import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/settings_screen.dart';
import '../screens/stats_screen.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'edit_profile_screen.dart';
import 'follow_list_screen.dart';
import 'leaderboard_screen.dart';
import 'notifications_screen.dart';
import 'social_models.dart';
import 'social_service.dart';
import 'social_widgets.dart';
import 'share_card.dart';
import '../badge_widgets.dart';
import 'terms_screen.dart';

/// Alt menüdeki "Profil" sekmesi.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final svc = context.watch<SocialService>();
    if (!svc.signedIn || svc.me == null) {
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            children: [
              PageHeader(
                title: 'Profil',
                actions: [
                  RoundIconButton(Icons.tune_rounded,
                      tooltip: 'Ayarlar', onTap: () => push(context, const SettingsScreen())),
                ],
              ),
              const SignInPrompt(
                title: 'Hesabını oluştur',
                text: 'Kullanıcı adı al, arkadaşlarını bul ve takip et, tablolarını paylaş, '
                    'beğen ve yorum yap. Haftalık çalışma sıralamasında yerini gör.',
              ),
              const SizedBox(height: 12),
              const _StatsLink(),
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
            child: Column(children: [PageHeader(title: 'Profil'), TermsGate()]),
          ),
        ),
      );
    }
    return UserProfileScreen(userId: svc.uid!, asTab: true);
  }
}

class _StatsLink extends StatelessWidget {
  const _StatsLink();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tt = Theme.of(context).textTheme;
    final week = List.generate(7, (i) {
      final n = DateTime.now();
      return s.secondsOn(DateTime(n.year, n.month, n.day - i));
    }).fold<int>(0, (a, b) => a + b);
    return AppCard(
      onTap: () => push(context, const StatsScreen(standalone: true)),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const IconBadge(Icons.insights_rounded, color: AppColors.violet, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('İstatistiklerim', style: tt.titleMedium),
                Text('Son 7 gün ${fmtDur(week)} · ${s.streak} gün seri', style: tt.bodySmall),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.pal.muted),
        ],
      ),
    );
  }
}

/// Bir kullanıcının profili (kendi profilin de dahil).
class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key, required this.userId, this.asTab = false});
  final String userId;
  final bool asTab;

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  Profile? _profile;
  FollowState _state = FollowState.none;
  bool _canView = false;
  List<Post> _posts = [];
  int? _weekSec;
  bool _loading = true;
  bool _more = true;
  bool _loadingMore = false;
  String? _error;
  bool _busy = false;
  bool _blocked = false;

  SocialService get _svc => context.read<SocialService>();
  bool get _isMe => widget.userId == _svc.uid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _profile == null;
      _error = null;
    });
    try {
      if (_isMe) _svc.syncStudy(context.read<AppStore>());
      final p = await _svc.profile(widget.userId);
      final st = await _svc.followState(widget.userId);
      final blocked = _isMe ? false : await _svc.isBlockedByMe(widget.userId);
      final cv = await _svc.canView(widget.userId);
      final posts = cv ? await _svc.feed('user', userId: widget.userId) : <Post>[];
      int? week;
      if (cv && p != null && (p.showStats || _isMe)) {
        try {
          week = await _svc.weeklySeconds(widget.userId);
        } catch (_) {}
      }
      if (_isMe) _svc.refreshMe();
      if (!mounted) return;
      setState(() {
        _profile = p;
        _blocked = blocked;
        _state = st;
        _canView = cv;
        _posts = posts;
        _more = posts.length >= 15;
        _weekSec = week;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = socialError(e);
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_more || _posts.isEmpty) return;
    _loadingMore = true;
    try {
      final more = await _svc.feed('user', userId: widget.userId, before: _posts.last.createdAt);
      if (mounted) {
        setState(() {
          _posts.addAll(more);
          _more = more.length >= 15;
        });
      }
    } catch (_) {}
    _loadingMore = false;
  }

  Future<void> _followTap() async {
    setState(() => _busy = true);
    try {
      switch (_state) {
        case FollowState.none:
          _state = await _svc.follow(widget.userId);
          if (_state == FollowState.following) await _load();
        case FollowState.pending:
          await _svc.unfollow(widget.userId);
          _state = FollowState.none;
        case FollowState.following:
          final ok = await confirmDialog(context, 'Takibi bırak?',
              _profile?.isPrivate == true ? 'Gizli hesap; tekrar görmek için yeniden istek göndermen gerekir.' : '',
              ok: 'Bırak');
          if (ok) {
            await _svc.unfollow(widget.userId);
            await _load();
          }
        case FollowState.self:
          break;
      }
    } catch (e) {
      if (mounted) snack(context, socialError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _menu() async {
    final name = _profile?.username ?? '';
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(_blocked ? Icons.lock_open_rounded : Icons.block_rounded, color: AppColors.red),
              title: Text(_blocked ? 'Engeli kaldır' : '@$name kullanıcısını engelle',
                  style: const TextStyle(color: AppColors.red)),
              subtitle: Text(_blocked
                  ? 'Birbirinizi yeniden bulabilirsiniz'
                  : 'Birbirinizin paylaşım ve yorumlarını görmezsiniz, takipler silinir'),
              onTap: () => Navigator.pop(c, 'block'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (v != 'block' || !mounted) return;
    try {
      if (_blocked) {
        await _svc.unblock(widget.userId);
      } else {
        final ok = await confirmDialog(context, '@$name engellensin mi?',
            'Karşılıklı takipler silinir. O kişi seni bulamaz, paylaşım ve yorumlarını göremezsin. Bildirim gönderilmez.',
            ok: 'Engelle');
        if (!ok) return;
        await _svc.block(widget.userId);
      }
      await _load();
    } catch (e) {
      if (mounted) snack(context, socialError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.watch<SocialService>();
    final p = _isMe ? (svc.me ?? _profile) : _profile;
    final tt = Theme.of(context).textTheme;

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null || p == null) {
      body = ListView(children: [
        EmptyState(icon: Icons.cloud_off_rounded, title: _error ?? 'Kullanıcı bulunamadı', text: 'Aşağı çekerek yenile'),
      ]);
    } else {
      body = NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 600) _loadMore();
          return false;
        },
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, widget.asTab ? 8 : 0, 20, 120),
          children: [
            if (widget.asTab)
              PageHeader(
                title: p.username,
                actions: [
                  Badge(
                    isLabelVisible: svc.unread > 0,
                    label: Text('${svc.unread}'),
                    backgroundColor: AppColors.orange,
                    child: RoundIconButton(Icons.notifications_none_rounded,
                        tooltip: 'Bildirimler', onTap: () => push(context, const NotificationsScreen())),
                  ),
                  RoundIconButton(Icons.tune_rounded,
                      tooltip: 'Ayarlar', onTap: () => push(context, const SettingsScreen())),
                ],
              ),
            _Header(
              profile: p,
              weekSec: _weekSec,
              canView: _canView,
              badgeIds: _isMe
                  ? {...p.serverBadges, ...context.watch<AppStore>().earnedBadges.keys}.toList()
                  : p.allBadges,
            ),
            const SizedBox(height: 16),
            if (_isMe)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        await push2(context, const EditProfileScreen());
                        _load();
                      },
                      child: const Text('Profili düzenle'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => push(context, const LeaderboardScreen()),
                      icon: const Icon(Icons.emoji_events_outlined, size: 18),
                      label: const Text('Sıralama'),
                    ),
                  ),
                ],
              )
            else if (_blocked)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52), foregroundColor: AppColors.red),
                  onPressed: _menu,
                  child: const Text('Engellendi · engeli kaldır'),
                ),
              )
            else
              _FollowButton(state: _state, busy: _busy, onTap: _followTap),
            if (_isMe) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                      onPressed: () => shareInvite(context),
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: const Text('Davet et'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => openShareCard(context),
                      icon: const Icon(Icons.ios_share_rounded, size: 18),
                      label: const Text('Haftamı paylaş'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const _StatsLink(),
            ],
            const SizedBox(height: 18),
            if (_blocked)
              const EmptyState(icon: Icons.block_rounded, color: AppColors.red, title: 'Bu kullanıcıyı engelledin')
            else if (!_canView)
              AppCard(
                padding: const EdgeInsets.fromLTRB(20, 26, 20, 26),
                child: Column(
                  children: [
                    const IconBadge(Icons.lock_rounded, color: AppColors.primary, size: 56),
                    const SizedBox(height: 12),
                    Text('Bu hesap gizli', style: tt.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      _state == FollowState.pending
                          ? 'Takip isteğin gönderildi. Kabul edilince paylaşımlarını göreceksin.'
                          : 'Paylaşımları görmek için takip isteği gönder.',
                      style: tt.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else if (_posts.isEmpty)
              EmptyState(
                icon: Icons.photo_library_outlined,
                title: _isMe ? 'Henüz paylaşımın yok' : 'Henüz paylaşım yok',
                text: _isMe ? 'Bir konunun sayfasında sağ üstteki paylaş düğmesine dokun.' : null,
              )
            else
              for (final post in _posts)
                PostCard(post: post, onDeleted: () => setState(() => _posts.remove(post))),
          ],
        ),
      );
    }

    final content = RefreshIndicator(onRefresh: _load, child: body);
    if (widget.asTab) return Scaffold(body: SafeArea(bottom: false, child: content));
    return Scaffold(
      appBar: AppBar(
        title: Text(p?.username ?? ''),
        actions: [
          if (!_isMe && p != null) IconButton(icon: const Icon(Icons.more_horiz_rounded), onPressed: _menu),
        ],
      ),
      body: content,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.profile, required this.weekSec, required this.canView, this.badgeIds = const []});
  final Profile profile;
  final int? weekSec;
  final bool canView;
  final List<String> badgeIds;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final p = profile;

    Widget count(String n, String label, VoidCallback? onTap) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  Text(n, style: tt.titleLarge),
                  Text(label, style: tt.bodySmall),
                ],
              ),
            ),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [AppColors.violet, AppColors.orange]),
              ),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(shape: BoxShape.circle, color: context.pal.bg),
                child: Avatar(name: p.displayName, url: p.avatarUrl, size: 80),
              ),
            ),
            const SizedBox(width: 12),
            count('${p.posts}', 'paylaşım', null),
            count('${p.followers}', 'takipçi',
                canView ? () => push(context, FollowListScreen(userId: p.id, followers: true, title: p.username)) : null),
            count('${p.following}', 'takip',
                canView ? () => push(context, FollowListScreen(userId: p.id, followers: false, title: p.username)) : null),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Flexible(child: Text(p.displayName, style: tt.titleMedium)),
            if (p.isPrivate) ...[
              const SizedBox(width: 6),
              Icon(Icons.lock_rounded, size: 15, color: context.pal.muted),
            ],
          ],
        ),
        if (p.school.isNotEmpty) Text(p.school, style: tt.labelMedium),
        if (p.faculty != null && p.faculty!.isNotEmpty && p.faculty != p.school)
          Text(p.faculty!, style: tt.labelMedium),
        if (p.bio.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(p.bio, style: tt.bodyMedium)),
        if ((weekSec != null && weekSec! > 0) || p.streak > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              if (weekSec != null && weekSec! > 0)
                PillTag('Bu hafta ${fmtDur(weekSec!)} çalıştı', color: AppColors.green, icon: Icons.schedule_rounded),
              if (p.streak > 0) PillTag('${p.streak} gün seri', color: AppColors.orange, icon: Icons.local_fire_department_rounded),
            ]),
          ),
        if (badgeIds.isNotEmpty) ...[
          const SizedBox(height: 12),
          BadgeStrip(ids: badgeIds),
        ],
      ],
    );
  }
}

class _FollowButton extends StatelessWidget {
  const _FollowButton({required this.state, required this.busy, required this.onTap});
  final FollowState state;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4))
        : Text(switch (state) {
            FollowState.none => 'Takip et',
            FollowState.pending => 'İstek gönderildi',
            FollowState.following => 'Takip ediliyor',
            FollowState.self => '',
          });
    return SizedBox(
      width: double.infinity,
      child: state == FollowState.none
          ? FilledButton(onPressed: busy ? null : onTap, child: child)
          : OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
              onPressed: busy ? null : onTap,
              child: child,
            ),
    );
  }
}
