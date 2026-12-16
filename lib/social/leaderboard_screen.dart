import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'profile_screen.dart';
import 'social_models.dart';
import 'social_service.dart';
import 'social_widgets.dart';

/// Ben ve takip ettiklerim arasında son 7 günün çalışma sıralaması.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  late Future<List<LeaderRow>> _f = _fetch();

  Future<List<LeaderRow>> _fetch() async {
    final svc = context.read<SocialService>();
    await svc.syncStudy(context.read<AppStore>());
    return svc.leaderboard();
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.read<SocialService>();
    final tt = Theme.of(context).textTheme;
    final p = context.pal;
    const medals = [Color(0xFFF5B000), Color(0xFFA0A7B4), Color(0xFFCD7F4E)];

    return Scaffold(
      appBar: AppBar(),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _f = _fetch());
          await _f;
        },
        child: FutureBuilder<List<LeaderRow>>(
          future: _f,
          builder: (context, snap) {
            final rows = snap.data ?? [];
            final top = rows.isEmpty ? 1 : (rows.first.seconds == 0 ? 1 : rows.first.seconds);
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
              children: [
                const PageHeader(subtitle: 'Sen ve takip ettiklerin · son 7 gün', title: 'Sıralama'),
                if (snap.connectionState != ConnectionState.done)
                  const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
                else if (snap.hasError)
                  EmptyState(icon: Icons.cloud_off_rounded, title: socialError(snap.error!))
                else if (rows.length <= 1)
                  const EmptyState(
                    icon: Icons.emoji_events_outlined,
                    color: AppColors.amber,
                    title: 'Rakiplerini ekle',
                    text: 'Arkadaşlarını takip et; çalışma sürelerini paylaşanlar burada seninle yarışır.',
                  ),
                for (var i = 0; i < rows.length; i++)
                  AppCard(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
                    color: rows[i].userId == svc.uid ? AppColors.primary.withAlpha(p.isDark ? 40 : 16) : null,
                    onTap: () => push(context, UserProfileScreen(userId: rows[i].userId)),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 30,
                          child: i < 3
                              ? Icon(Icons.emoji_events_rounded, color: medals[i], size: 24)
                              : Text('${i + 1}', style: tt.titleMedium?.copyWith(color: p.muted), textAlign: TextAlign.center),
                        ),
                        const SizedBox(width: 8),
                        Avatar(
                          name: rows[i].fullName.isEmpty ? rows[i].username : rows[i].fullName,
                          url: rows[i].avatarUrl,
                          size: 42,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      rows[i].userId == svc.uid ? '${rows[i].username} (sen)' : rows[i].username,
                                      style: tt.titleSmall,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(fmtDur(rows[i].seconds), style: tt.titleSmall),
                                ],
                              ),
                              const SizedBox(height: 7),
                              SoftBar(
                                value: rows[i].seconds / top,
                                color: i < 3 ? medals[i] : AppColors.primary,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
