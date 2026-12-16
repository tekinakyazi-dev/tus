import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../widgets.dart';
import 'topic_detail_screen.dart';

class TopicsScreen extends StatefulWidget {
  const TopicsScreen({super.key, required this.subjectId});
  final String subjectId;

  @override
  State<TopicsScreen> createState() => _TopicsScreenState();
}

class _TopicsScreenState extends State<TopicsScreen> {
  int _sort = 0; // 0 sıralı, 1 en eski tekrar, 2 zayıflar önce, 3 yıldızlılar

  static const _sortLabels = ['Varsayılan sıra', 'En uzun süredir bakılmayan', 'Zayıflar önce', 'Sadece yıldızlılar'];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final sub = s.subject(widget.subjectId);
    if (sub == null) return const Scaffold();

    var list = [...sub.topics];
    switch (_sort) {
      case 1:
        list.sort((a, b) => (b.daysSince ?? 99999).compareTo(a.daysSince ?? 99999));
      case 2:
        const rank = [1, 0, 2, 3]; // belirsiz=1, zayıf=0, orta=2, iyi=3
        list.sort((a, b) => rank[a.level].compareTo(rank[b.level]));
      case 3:
        list = list.where((t) => t.starred).toList();
    }

    final color = Color(sub.color);
    return Scaffold(
      appBar: AppBar(
        title: Text(sub.name),
        actions: [
          PopupMenuButton<int>(
            icon: const Icon(Icons.sort),
            tooltip: 'Sırala',
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (_) => [
              for (var i = 0; i < _sortLabels.length; i++)
                CheckedPopupMenuItem(value: i, checked: _sort == i, child: Text(_sortLabels[i])),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Konu ekle',
        onPressed: () async {
          final title = await askText(context, title: 'Yeni konu', hint: 'Örn. Glikojen depo hastalıkları', ok: 'Ekle');
          if (title != null) s.addTopic(sub, title);
        },
        child: const Icon(Icons.add),
      ),
      body: list.isEmpty
          ? EmptyHint(
              icon: _sort == 3 ? Icons.star_border : Icons.topic_outlined,
              text: _sort == 3 ? 'Yıldızlı konu yok.\nÖnemli konuları yıldızla işaretleyebilirsin.' : 'Henüz konu yok. + ile ekle.',
            )
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 56),
              itemBuilder: (context, i) {
                final t = list[i];
                final info = [
                  agoText(t),
                  if (t.photoCount > 0) '${t.photoCount} foto',
                  if (t.noteCount > 0) '${t.noteCount} not',
                ].join(' · ');
                return ListTile(
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: color.withAlpha(30),
                    child: Icon(Icons.circle, size: 12, color: levelColors[t.level]),
                  ),
                  title: Text(t.title),
                  subtitle: Text(info),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (t.isDue) Icon(Icons.replay, size: 20, color: Theme.of(context).colorScheme.primary),
                      if (t.starred) const Icon(Icons.star, size: 20, color: Colors.amber),
                    ],
                  ),
                  onTap: () => push(context, TopicDetailScreen(topicId: t.id)),
                  onLongPress: () => _topicMenu(context, s, t),
                );
              },
            ),
    );
  }

  void _topicMenu(BuildContext context, AppStore s, Topic t) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(t.starred ? Icons.star : Icons.star_border),
              title: Text(t.starred ? 'Yıldızı kaldır' : 'Yıldızla'),
              onTap: () {
                Navigator.pop(c);
                s.toggleStar(t);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Adını değiştir'),
              onTap: () async {
                Navigator.pop(c);
                final v = await askText(context, title: 'Konu adı', initial: t.title);
                if (v != null) s.renameTopic(t, v);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Sil'),
              onTap: () async {
                Navigator.pop(c);
                final ok = await confirmDialog(
                    context, 'Konu silinsin mi?', '"${t.title}" ve içindeki tüm not ve fotoğraflar silinecek.');
                if (ok) s.deleteTopic(t);
              },
            ),
          ],
        ),
      ),
    );
  }
}
