import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'profile_screen.dart';
import 'share_card.dart';
import 'social_models.dart';
import 'social_service.dart';
import 'faculty_picker.dart';
import 'social_widgets.dart';

const _medals = [Color(0xFFF5B000), Color(0xFFA0A7B4), Color(0xFFCD7F4E)];

/// Haftalık sıralama: takip ettiklerim, fakültem, fakülteler.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  late int _tab = widget.initialTab;
  final Map<int, Future<Object>> _f = {};

  Future<Object> _fetch(int tab) async {
    final svc = context.read<SocialService>();
    await svc.syncStudy(context.read<AppStore>());
    return switch (tab) {
      1 => svc.facultyLeaderboard(),
      2 => svc.facultyRanking(),
      _ => svc.leaderboard(),
    };
  }

  Future<Object> _future(int tab) => _f[tab] ??= _fetch(tab);

  @override
  Widget build(BuildContext context) {
    final svc = context.watch<SocialService>();
    final faculty = svc.me?.faculty;

    return Scaffold(
      appBar: AppBar(),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _f.remove(_tab));
          await _future(_tab);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
          children: [
            PageHeader(
              subtitle: 'Son 7 günün çalışma süresi',
              title: 'Sıralama',
              actions: [
                RoundIconButton(Icons.ios_share_rounded, tooltip: 'Sıramı paylaş', onTap: () => _shareRank(context)),
              ],
            ),
            PillToggle<int>(
              options: const [(0, 'Takip', null), (1, 'Fakültem', null), (2, 'Fakülteler', null)],
              value: _tab,
              onChanged: (v) => setState(() => _tab = v),
            ),
            const SizedBox(height: 14),
            if (_tab != 0 && (faculty == null || faculty.isEmpty))
              _FacultyPrompt(onDone: () => setState(_f.clear))
            else
              FutureBuilder<Object>(
                future: _future(_tab),
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
                  }
                  if (snap.hasError) return EmptyState(icon: Icons.cloud_off_rounded, title: socialError(snap.error!));
                  final data = snap.data;
                  if (data is List<FacultyRow>) return _FacultyList(rows: data, mine: faculty);
                  final rows = (data as List<LeaderRow>?) ?? const <LeaderRow>[];
                  if (rows.length <= 1) {
                    return EmptyState(
                      icon: Icons.emoji_events_outlined,
                      color: AppColors.amber,
                      title: _tab == 0 ? 'Rakiplerini ekle' : 'Fakültenden henüz kimse yok',
                      text: _tab == 0
                          ? 'Arkadaşlarını takip et; çalışma sürelerini paylaşanlar burada seninle yarışır.'
                          : 'Fakülte arkadaşlarını davet et, ligi birlikte başlatın.',
                    );
                  }
                  return Column(children: [
                    if (_tab == 1)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text('$faculty ligi', style: Theme.of(context).textTheme.titleMedium),
                      ),
                    for (var i = 0; i < rows.length; i++) _LeaderTile(row: rows[i], rank: i, top: rows.first.seconds),
                  ]);
                },
              ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => shareInvite(context),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: const Text('Arkadaşını davet et'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _shareRank(BuildContext context) async {
    final svc = context.read<SocialService>();
    String? text;
    try {
      final data = await _future(_tab);
      if (data is List<LeaderRow>) {
        final i = data.indexWhere((r) => r.userId == svc.uid);
        if (i >= 0 && data.length > 1) {
          text = _tab == 1 ? '${svc.me?.faculty} liginde ${i + 1}. sıradayım' : 'Arkadaşlarım arasında ${i + 1}. sıradayım';
        }
      } else if (data is List<FacultyRow>) {
        final i = data.indexWhere((r) => r.faculty == svc.me?.faculty);
        if (i >= 0) text = 'Fakültem ${i + 1}. sırada';
      }
    } catch (_) {}
    if (context.mounted) openShareCard(context, rankText: text);
  }
}

class _LeaderTile extends StatelessWidget {
  const _LeaderTile({required this.row, required this.rank, required this.top});
  final LeaderRow row;
  final int rank;
  final int top;

  @override
  Widget build(BuildContext context) {
    final svc = context.read<SocialService>();
    final tt = Theme.of(context).textTheme;
    final p = context.pal;
    final me = row.userId == svc.uid;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
      color: me ? AppColors.primary.withAlpha(p.isDark ? 40 : 16) : null,
      onTap: () => push(context, UserProfileScreen(userId: row.userId)),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: rank < 3
                ? Icon(Icons.emoji_events_rounded, color: _medals[rank], size: 24)
                : Text('${rank + 1}', style: tt.titleMedium?.copyWith(color: p.muted), textAlign: TextAlign.center),
          ),
          const SizedBox(width: 8),
          Avatar(name: row.fullName.isEmpty ? row.username : row.fullName, url: row.avatarUrl, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(me ? '${row.username} (sen)' : row.username,
                          style: tt.titleSmall, overflow: TextOverflow.ellipsis),
                    ),
                    Text(fmtDur(row.seconds), style: tt.titleSmall),
                  ],
                ),
                const SizedBox(height: 7),
                SoftBar(value: top == 0 ? 0 : row.seconds / top, color: rank < 3 ? _medals[rank] : AppColors.primary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FacultyList extends StatelessWidget {
  const _FacultyList({required this.rows, required this.mine});
  final List<FacultyRow> rows;
  final String? mine;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final p = context.pal;
    if (rows.isEmpty) {
      return const EmptyState(
        icon: Icons.account_balance_rounded,
        color: AppColors.amber,
        title: 'Fakülteler ligi yakında',
        text: 'En az 3 aktif üyesi olan fakülteler, üye başına ortalama haftalık süreye göre burada sıralanır.',
      );
    }
    final top = rows.first.avgSeconds == 0 ? 1 : rows.first.avgSeconds;
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          AppCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
            color: rows[i].faculty == mine ? AppColors.primary.withAlpha(p.isDark ? 40 : 16) : null,
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: i < 3
                      ? Icon(Icons.emoji_events_rounded, color: _medals[i], size: 24)
                      : Text('${i + 1}', style: tt.titleMedium?.copyWith(color: p.muted), textAlign: TextAlign.center),
                ),
                const SizedBox(width: 8),
                const IconBadge(Icons.account_balance_rounded, color: AppColors.primary, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rows[i].faculty, style: tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                      Text('Üye başına ${fmtDur(rows[i].avgSeconds)} · ${rows[i].members} aktif üye', style: tt.bodySmall),
                      const SizedBox(height: 6),
                      SoftBar(value: rows[i].avgSeconds / top, color: i < 3 ? _medals[i] : AppColors.primary),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _FacultyPrompt extends StatelessWidget {
  const _FacultyPrompt({required this.onDone});
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        children: [
          const IconBadge(Icons.account_balance_rounded, color: AppColors.primary, size: 60),
          const SizedBox(height: 14),
          Text('Fakülteni seç, lige katıl', style: tt.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text('Fakültendeki herkesle haftalık sıralamaya girersin; fakülten de diğer fakültelerle yarışır.',
              style: tt.bodySmall?.copyWith(height: 1.5), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () async {
                final svc = context.read<SocialService>();
                final v = await pickFaculty(context);
                if (v == null || v.isEmpty) return;
                try {
                  await svc.updateProfile({'faculty': v});
                } catch (e) {
                  if (context.mounted) snack(context, socialError(e));
                }
                onDone();
              },
              child: const Text('Fakülteni seç'),
            ),
          ),
        ],
      ),
    );
  }
}
