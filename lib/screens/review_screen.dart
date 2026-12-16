import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../widgets.dart';
import 'topic_detail_screen.dart';

/// "Bugün tekrar zamanı gelenler" ve "uzun süredir bakılmayanlar" listesi.
class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final due = s.dueTopics();
    final stale = s.staleTopics();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Tekrar'),
          bottom: TabBar(tabs: [
            Tab(text: 'Zamanı gelen (${due.length})'),
            Tab(text: 'Uzun süredir (${stale.length})'),
          ]),
        ),
        body: TabBarView(children: [
          _list(context, due, 'Bugün tekrar edilecek konu yok 🎉\nNot ya da fotoğraf eklediğin konular burada sırayla karşına çıkar.'),
          _list(context, stale, '${s.settings.staleDays} günden uzun süredir bakmadığın konu yok 👏'),
        ]),
      ),
    );
  }

  Widget _list(BuildContext context, List<Topic> topics, String empty) {
    if (topics.isEmpty) return EmptyHint(icon: Icons.task_alt, text: empty);
    final s = context.read<AppStore>();
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: topics.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
      itemBuilder: (context, i) {
        final t = topics[i];
        final sub = s.subject(t.subjectId);
        final color = sub == null ? Colors.grey : Color(sub.color);
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: color.withAlpha(36),
            foregroundColor: color,
            child: Icon(subjectIcon(t.subjectId)),
          ),
          title: Text(t.title),
          subtitle: Text('${sub?.name ?? ''} · ${agoText(t)}'),
          trailing: IconButton(
            tooltip: 'Tekrar ettim',
            icon: const Icon(Icons.check_circle_outline),
            onPressed: () {
              if (!s.markReviewed(t)) return;
              snack(context, '"${t.title}" tekrar edildi',
                  action: SnackBarAction(label: 'Geri al', onPressed: () => s.undoReview(t)));
            },
          ),
          onTap: () => push(context, TopicDetailScreen(topicId: t.id)),
        );
      },
    );
  }
}
