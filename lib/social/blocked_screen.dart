import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ui.dart';
import '../widgets.dart';
import 'social_models.dart';
import 'social_service.dart';
import 'social_widgets.dart';

/// Engellenen hesaplar; buradan engel kaldırılır.
class BlockedScreen extends StatefulWidget {
  const BlockedScreen({super.key});

  @override
  State<BlockedScreen> createState() => _BlockedScreenState();
}

class _BlockedScreenState extends State<BlockedScreen> {
  late Future<List<Profile>> _f = context.read<SocialService>().blockedUsers();

  @override
  Widget build(BuildContext context) {
    final svc = context.read<SocialService>();
    return Scaffold(
      appBar: AppBar(title: const Text('Engellenen hesaplar')),
      body: FutureBuilder<List<Profile>>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return EmptyState(icon: Icons.cloud_off_rounded, title: socialError(snap.error!));
          final list = snap.data ?? [];
          if (list.isEmpty) return const EmptyState(icon: Icons.block_rounded, title: 'Engellediğin kimse yok');
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: list.length,
            itemBuilder: (_, i) => UserTile(
              profile: list[i],
              onTap: () {},
              trailing: TextButton(
                onPressed: () async {
                  try {
                    await svc.unblock(list[i].id);
                    setState(() => _f = svc.blockedUsers());
                  } catch (e) {
                    if (context.mounted) snack(context, socialError(e));
                  }
                },
                child: const Text('Engeli kaldır'),
              ),
            ),
          );
        },
      ),
    );
  }
}
