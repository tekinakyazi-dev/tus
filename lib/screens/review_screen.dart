import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'cards_screen.dart';
import 'topic_detail_screen.dart';

/// "Bugün tekrar zamanı gelenler" ve "uzun süredir bakılmayanlar".
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final due = s.dueTopics();
    final stale = s.staleTopics();
    final cards = s.dueCards();
    final list = _tab == 0 ? due : stale;

    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
        children: [
          const PageHeader(subtitle: 'Aralıklı tekrar', title: 'Tekrar'),
          PillToggle<int>(
            options: [
              (0, 'Konular · ${due.length}', null),
              (2, 'Kartlar · ${cards.length}', null),
              (1, 'Uzun süredir · ${stale.length}', null),
            ],
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          const SizedBox(height: 14),
          if (_tab == 2) ...[
            if (cards.isEmpty)
              const EmptyState(
                icon: Icons.style_outlined,
                color: AppColors.pink,
                title: 'Bugün çalışılacak kart yok',
                text: 'Konu sayfalarında kendi soru-cevap kartlarını oluşturabilirsin.',
              )
            else
              AppCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const IconBadge(Icons.style_rounded, color: AppColors.pink, size: 48),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text('${cards.length} kartın tekrar zamanı geldi',
                            style: Theme.of(context).textTheme.titleMedium),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => push(context, CardStudyScreen(cards: cards, title: 'Bugünün kartları')),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Kartlarla çalış'),
                    ),
                  ],
                ),
              ),
          ] else if (list.isEmpty)
            EmptyState(
              icon: Icons.task_alt_rounded,
              color: AppColors.green,
              title: _tab == 0 ? 'Bugün tekrar edilecek konu yok' : 'Unutulmaya yüz tutan konu yok',
              text: _tab == 0
                  ? 'Not ya da fotoğraf eklediğin konular, tekrar zamanı gelince burada sırayla çıkar.'
                  : '${s.settings.staleDays} günden uzun süredir bakmadığın konu yok.',
            ),
          if (_tab != 2)
            for (final t in list) _ReviewTile(topic: t),
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.topic});
  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final tt = Theme.of(context).textTheme;
    final t = topic;
    final sub = s.subject(t.subjectId);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      onTap: () => push(context, TopicDetailScreen(topicId: t.id)),
      child: Row(
        children: [
          IconBadge(subjectIcon(t.subjectId), color: subjectColor(t.subjectId), size: 42),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.title, style: tt.titleSmall?.copyWith(fontSize: 15)),
                const SizedBox(height: 2),
                Text('${sub?.name ?? ''} · ${agoText(t)}', style: tt.bodySmall),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Tekrar ettim',
            icon: const Icon(Icons.check_circle_outline_rounded, color: AppColors.green, size: 28),
            onPressed: () {
              if (!s.markReviewed(t)) return;
              snack(context, '"${t.title}" tekrar edildi',
                  action: SnackBarAction(label: 'Geri al', onPressed: () => s.undoReview(t)));
            },
          ),
        ],
      ),
    );
  }
}
