import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../widgets.dart';
import 'review_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';
import 'topics_screen.dart';

class SubjectsScreen extends StatelessWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final due = s.dueTopics().length;
    final stale = s.staleTopics().length;
    final exam = s.daysToExam;

    return Scaffold(
      appBar: AppBar(
        title: const Text('TUS Defterim'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Konu ve notlarda ara',
            onPressed: () => push(context, const SearchScreen()),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Ayarlar',
            onPressed: () => push(context, const SettingsScreen()),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (exam != null) _ExamBanner(days: exam),
          _ReviewCard(due: due, stale: stale, staleDays: s.settings.staleDays),
          const SectionHeader('TEMEL BİLİMLER'),
          for (final sub in s.subjects.where((x) => x.group == 'temel')) _SubjectTile(subject: sub),
          const SectionHeader('KLİNİK BİLİMLER'),
          for (final sub in s.subjects.where((x) => x.group == 'klinik')) _SubjectTile(subject: sub),
        ],
      ),
    );
  }
}

class _ExamBanner extends StatelessWidget {
  const _ExamBanner({required this.days});
  final int days;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(Icons.flag_outlined, color: cs.onTertiaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                days == 0 ? 'Sınav bugün, başarılar! 🍀' : "TUS'a $days gün kaldı",
                style: TextStyle(color: cs.onTertiaryContainer, fontWeight: FontWeight.w600, fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.due, required this.stale, required this.staleDays});
  final int due, stale, staleDays;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => push(context, const ReviewScreen()),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: cs.primary,
                foregroundColor: cs.onPrimary,
                child: Text('$due', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      due == 0 ? 'Bugün tekrar edilecek konu yok' : 'Bugün tekrar zamanı gelen konu',
                      style: TextStyle(color: cs.onPrimaryContainer, fontWeight: FontWeight.w600, fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      stale == 0 ? 'Unutulmaya yüz tutan konu yok 👏' : '$stale konuya $staleDays+ gündür bakılmadı',
                      style: TextStyle(color: cs.onPrimaryContainer.withAlpha(200)),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: cs.onPrimaryContainer),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubjectTile extends StatelessWidget {
  const _SubjectTile({required this.subject});
  final Subject subject;

  @override
  Widget build(BuildContext context) {
    final total = subject.topics.length;
    final reviewed = subject.topics.where((t) => t.reviewCount > 0).length;
    final photos = subject.topics.fold<int>(0, (a, t) => a + t.photoCount);
    final dueN = subject.topics.where((t) => t.isDue).length;
    final color = Color(subject.color);
    final small = Theme.of(context).textTheme.bodySmall;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => push(context, TopicsScreen(subjectId: subject.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: color.withAlpha(36),
                    foregroundColor: color,
                    child: Icon(subjectIcon(subject.id)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(subject.name, style: Theme.of(context).textTheme.titleMedium),
                        Text('$reviewed/$total konu tekrar edildi · $photos foto', style: small),
                      ],
                    ),
                  ),
                  if (dueN > 0)
                    Chip(
                      avatar: const Icon(Icons.replay, size: 16),
                      label: Text('$dueN'),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                    ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : reviewed / total,
                  minHeight: 6,
                  color: color,
                  backgroundColor: color.withAlpha(30),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
