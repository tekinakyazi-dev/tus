import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../widgets.dart';
import 'topic_detail_screen.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();

    final days = List.generate(7, (i) => DateTime(now.year, now.month, now.day - 6 + i));
    final vals = days.map(s.secondsOn).toList();
    final weekTotal = vals.fold<int>(0, (a, b) => a + b);
    final goal = s.settings.dailyGoalMin * 60;
    final maxV = [goal, ...vals].reduce((a, b) => a > b ? a : b);

    final bySubject = s.secondsBySubject();
    final maxSub = bySubject.values.fold<int>(1, (a, b) => a > b ? a : b);
    final totalReviews = s.allTopics.fold<int>(0, (a, t) => a + t.reviewCount);
    final totalPhotos = s.allTopics.fold<int>(0, (a, t) => a + t.photoCount);
    final weak = s.allTopics.where((t) => t.level == 1).toList();

    Widget tile(IconData icon, String value, String label) => Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
              child: Column(
                children: [
                  Icon(icon, color: cs.primary),
                  const SizedBox(height: 6),
                  Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                  Text(label, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('İstatistik')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
        children: [
          Row(children: [
            tile(Icons.local_fire_department_outlined, '${s.streak}', 'gün seri'),
            tile(Icons.schedule, fmtShort(weekTotal), 'son 7 gün'),
            tile(Icons.replay, '$totalReviews', 'tekrar'),
            tile(Icons.photo_outlined, '$totalPhotos', 'fotoğraf'),
          ]),
          const SectionHeader('SON 7 GÜN'),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
              child: SizedBox(
                height: 170,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(vals[i] == 0 ? '' : fmtShort(vals[i]), style: const TextStyle(fontSize: 10)),
                            const SizedBox(height: 4),
                            Container(
                              height: maxV == 0 ? 0 : 110 * vals[i] / maxV,
                              margin: const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                color: vals[i] >= goal ? Colors.green : cs.primary,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              DateFormat('E').format(days[i]),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: i == 6 ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SectionHeader('DERSLER'),
          Card(
            child: Column(
              children: [
                for (final sub in s.subjects) _subjectRow(context, sub, bySubject[sub.id] ?? 0, maxSub),
              ],
            ),
          ),
          if (weak.isNotEmpty) ...[
            const SectionHeader('ZAYIF İŞARETLEDİĞİN KONULAR'),
            Card(
              child: Column(
                children: [
                  for (final t in weak)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.circle, size: 12, color: Colors.redAccent),
                      title: Text(t.title),
                      subtitle: Text('${s.subject(t.subjectId)?.name ?? ''} · ${agoText(t)}'),
                      onTap: () => push(context, TopicDetailScreen(topicId: t.id)),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _subjectRow(BuildContext context, Subject sub, int sec, int maxSec) {
    final color = Color(sub.color);
    final total = sub.topics.length;
    final reviewed = sub.topics.where((t) => t.reviewCount > 0).length;
    final pct = total == 0 ? 0 : (reviewed * 100 / total).round();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(subjectIcon(sub.id), size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(child: Text(sub.name, style: const TextStyle(fontWeight: FontWeight.w600))),
              Text('%$pct kapsam · ${fmtDur(sec)}', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: maxSec == 0 ? 0 : sec / maxSec,
              minHeight: 6,
              color: color,
              backgroundColor: color.withAlpha(30),
            ),
          ),
        ],
      ),
    );
  }
}
