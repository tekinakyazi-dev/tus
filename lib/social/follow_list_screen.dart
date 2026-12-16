import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ui.dart';
import '../widgets.dart';
import 'social_models.dart';
import 'social_service.dart';
import 'social_widgets.dart';

/// Takipçiler / takip edilenler listesi.
class FollowListScreen extends StatefulWidget {
  const FollowListScreen({super.key, required this.userId, required this.followers, required this.title});
  final String userId;
  final bool followers;
  final String title;

  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen> {
  late Future<List<Profile>> _f = _fetch();

  Future<List<Profile>> _fetch() {
    final svc = context.read<SocialService>();
    return widget.followers ? svc.followers(widget.userId) : svc.followingOf(widget.userId);
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.read<SocialService>();
    final mine = widget.userId == svc.uid;
    return Scaffold(
      appBar: AppBar(title: Text(widget.followers ? 'Takipçiler' : 'Takip edilenler')),
      body: FutureBuilder<List<Profile>>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return EmptyState(icon: Icons.cloud_off_rounded, title: socialError(snap.error!));
          }
          final list = snap.data ?? [];
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.people_outline_rounded,
              title: widget.followers ? 'Henüz takipçi yok' : 'Henüz kimse takip edilmiyor',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: list.length,
            itemBuilder: (_, i) => UserTile(
              profile: list[i],
              trailing: mine
                  ? TextButton(
                      onPressed: () async {
                        try {
                          if (widget.followers) {
                            await svc.removeFollower(list[i].id);
                          } else {
                            await svc.unfollow(list[i].id);
                          }
                          setState(() => _f = _fetch());
                        } catch (e) {
                          if (context.mounted) snack(context, socialError(e));
                        }
                      },
                      child: Text(widget.followers ? 'Çıkar' : 'Bırak'),
                    )
                  : null,
            ),
          );
        },
      ),
    );
  }
}
