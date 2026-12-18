import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'topic_detail_screen.dart';

class TopicsScreen extends StatefulWidget {
  const TopicsScreen({super.key, required this.subjectId});
  final String subjectId;

  @override
  State<TopicsScreen> createState() => _TopicsScreenState();
}

class _TopicsScreenState extends State<TopicsScreen> {
  int _filter = 0;
  final Set<String> _open = {}; // açık ana başlıklar
  static const _filters = ['Tümü', 'Uzun süredir', 'Zayıflar önce', 'Yıldızlı', 'Tekrar zamanı'];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final sub = s.subject(widget.subjectId);
    if (sub == null) return const Scaffold();
    final tt = Theme.of(context).textTheme;
    final color = subjectColor(sub.id);

    var list = [...sub.topics];
    switch (_filter) {
      case 1:
        list.sort((a, b) => (b.daysSince ?? 99999).compareTo(a.daysSince ?? 99999));
      case 2:
        const rank = [1, 0, 2, 3];
        list.sort((a, b) => rank[a.level].compareTo(rank[b.level]));
      case 3:
        list = list.where((t) => t.starred).toList();
      case 4:
        list = list.where((t) => t.isDue).toList();
    }

    final total = sub.topics.length;
    final sections = sub.topics.map((t) => t.section).whereType<String>().toSet().length;
    final reviewed = sub.topics.where((t) => t.reviewCount > 0).length;
    final photos = sub.topics.fold<int>(0, (a, t) => a + t.photoCount);
    final pct = total == 0 ? 0.0 : reviewed / total;

    return Scaffold(
      appBar: AppBar(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final title = await askText(context, title: 'Yeni konu', hint: 'Örn. Glikojen depo hastalıkları', ok: 'Ekle');
          if (title != null) s.addTopic(sub, title);
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Konu ekle'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
        children: [
          Row(
            children: [
              IconBadge(subjectIcon(sub.id), color: color, size: 58),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sub.name, style: tt.headlineMedium),
                    const SizedBox(height: 2),
                    Text(
                        sections > 0
                            ? '$sections ana başlık · $total konu · $photos fotoğraf'
                            : '$total konu · $photos fotoğraf',
                        style: tt.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: SoftBar(value: pct, color: color, height: 8)),
              const SizedBox(width: 12),
              Text('%${(pct * 100).round()} tekrar edildi', style: tt.labelMedium),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ChoicePill(
                label: _filters[i],
                selected: _filter == i,
                onTap: () => setState(() => _filter = i),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (list.isEmpty)
            EmptyState(
              icon: _filter == 3 ? Icons.star_outline_rounded : Icons.topic_outlined,
              color: color,
              title: _filter == 3
                  ? 'Yıldızlı konu yok'
                  : _filter == 4
                      ? 'Tekrar zamanı gelen konu yok'
                      : 'Henüz konu yok',
              text: _filter == 3 ? 'Önemli konuları yıldızla, burada topla.' : null,
            ),
          if (_filter == 0)
            ..._grouped(context, s, sub, list, color)
          else
            for (final t in list)
              _TopicCard(topic: t, showSection: true, onLongPress: () => _topicMenu(context, s, t)),
        ],
      ),
    );
  }

  /// Konular ana başlıklar altında, açılıp kapanan gruplar hâlinde.
  /// Ana başlığı olmayan (kullanıcının kendi eklediği) konular en üstte durur.
  List<Widget> _grouped(BuildContext context, AppStore s, Subject sub, List<Topic> list, Color color) {
    final own = list.where((t) => t.section == null).toList();
    final groups = <String, List<Topic>>{};
    for (final t in list) {
      if (t.section != null) groups.putIfAbsent(t.section!, () => []).add(t);
    }
    return [
      if (own.isNotEmpty && groups.isNotEmpty)
        const SectionTitle('Kendi konuların'),
      for (final t in own) _TopicCard(topic: t, onLongPress: () => _topicMenu(context, s, t)),
      if (own.isNotEmpty && groups.isNotEmpty) const SizedBox(height: 8),
      for (final e in groups.entries) ...[
        _SectionHeader(
          title: e.key,
          topics: e.value,
          color: color,
          open: _open.contains(e.key),
          onTap: () => setState(() => _open.contains(e.key) ? _open.remove(e.key) : _open.add(e.key)),
          onAdd: () async {
            final title = await askText(context, title: 'Yeni alt başlık', hint: e.key, ok: 'Ekle');
            if (title != null) {
              s.addTopic(sub, title, section: e.key);
              setState(() => _open.add(e.key));
            }
          },
        ),
        if (_open.contains(e.key))
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Column(
              children: [
                for (final t in e.value) _TopicCard(topic: t, onLongPress: () => _topicMenu(context, s, t)),
              ],
            ),
          ),
      ],
    ];
  }

  void _topicMenu(BuildContext context, AppStore s, Topic t) {
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(t.starred ? Icons.star_rounded : Icons.star_outline_rounded),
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
              leading: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
              title: const Text('Sil', style: TextStyle(color: AppColors.red)),
              onTap: () async {
                Navigator.pop(c);
                final ok = await confirmDialog(
                    context, 'Konu silinsin mi?', '"${t.title}" ve içindeki tüm not ve fotoğraflar silinecek.');
                if (ok) s.deleteTopic(t);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.topics,
    required this.color,
    required this.open,
    required this.onTap,
    required this.onAdd,
  });
  final String title;
  final List<Topic> topics;
  final Color color;
  final bool open;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final tt = Theme.of(context).textTheme;
    final reviewed = topics.where((t) => t.reviewCount > 0).length;
    final due = topics.where((t) => t.isDue).length;
    final notes = topics.fold<int>(0, (a, t) => a + t.entries.length);
    final meta = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.muted);

    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      onTap: onTap,
      child: Row(
        children: [
          AnimatedRotation(
            turns: open ? .25 : 0,
            duration: const Duration(milliseconds: 180),
            child: Icon(Icons.chevron_right_rounded, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: tt.titleSmall?.copyWith(fontSize: 15)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: SoftBar(value: topics.isEmpty ? 0 : reviewed / topics.length, color: color, height: 5),
                    ),
                    const SizedBox(width: 10),
                    Text('$reviewed/${topics.length}', style: meta),
                    if (notes > 0) ...[
                      const SizedBox(width: 10),
                      Icon(Icons.notes_rounded, size: 14, color: p.muted),
                      const SizedBox(width: 3),
                      Text('$notes', style: meta),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (due > 0)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: PillTag('$due tekrar', color: AppColors.orange),
            ),
          IconButton(
            tooltip: 'Alt başlık ekle',
            onPressed: onAdd,
            icon: Icon(Icons.add_rounded, color: p.muted),
          ),
        ],
      ),
    );
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({required this.topic, required this.onLongPress, this.showSection = false});
  final Topic topic;
  final VoidCallback onLongPress;
  final bool showSection;

  @override
  Widget build(BuildContext context) {
    final t = topic;
    final p = context.pal;
    final tt = Theme.of(context).textTheme;
    final meta = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.muted);

    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      onTap: () => push(context, TopicDetailScreen(topicId: t.id)),
      onLongPress: onLongPress,
      child: Row(
        children: [
          Container(
            width: 4,
            height: 38,
            decoration: BoxDecoration(
              color: t.level == 0 ? p.border : levelColors[t.level],
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.title, style: tt.titleSmall?.copyWith(fontSize: 15)),
                if (showSection && t.section != null) ...[
                  const SizedBox(height: 2),
                  Text(t.section!, style: meta, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.history_rounded, size: 14, color: p.muted),
                    const SizedBox(width: 4),
                    Flexible(child: Text(agoText(t), style: meta, overflow: TextOverflow.ellipsis)),
                    if (t.photoCount > 0) ...[
                      const SizedBox(width: 10),
                      Icon(Icons.image_outlined, size: 14, color: p.muted),
                      const SizedBox(width: 3),
                      Text('${t.photoCount}', style: meta),
                    ],
                    if (t.noteCount > 0) ...[
                      const SizedBox(width: 10),
                      Icon(Icons.notes_rounded, size: 14, color: p.muted),
                      const SizedBox(width: 3),
                      Text('${t.noteCount}', style: meta),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (t.isDue) const PillTag('Tekrar', color: AppColors.orange),
          if (t.starred)
            const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Icon(Icons.star_rounded, color: AppColors.amber, size: 22),
            ),
        ],
      ),
    );
  }
}
