import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'exams_screen.dart';
import 'questions_screen.dart';
import 'topic_detail_screen.dart';
import '../badge_widgets.dart';
import '../social/share_card.dart';
import '../social/social_service.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key, this.standalone = false});
  final bool standalone;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final p = context.pal;
    final tt = Theme.of(context).textTheme;
    final now = DateTime.now();

    final days = List.generate(7, (i) => DateTime(now.year, now.month, now.day - 6 + i));
    final vals = days.map(s.secondsOn).toList();
    final weekTotal = vals.fold<int>(0, (a, b) => a + b);
    final goal = s.settings.dailyGoalMin * 60;
    final maxV = [goal, ...vals].reduce((a, b) => a > b ? a : b);

    final bySubject = s.secondsBySubject();
    final totalReviews = s.allTopics.fold<int>(0, (a, t) => a + t.reviewCount);
    final totalPhotos = s.allTopics.fold<int>(0, (a, t) => a + t.photoCount);
    final allTopics = s.allTopics.length;
    final reviewedTopics = s.allTopics.where((t) => t.reviewCount > 0).length;
    final weak = s.allTopics.where((t) => t.level == 1).toList();

    return Scaffold(
      appBar: standalone ? AppBar() : null,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, standalone ? 0 : 8, 20, standalone ? 40 : 120),
          children: [
            PageHeader(
              subtitle: 'Son 7 günde ${fmtDur(weekTotal)}',
              title: 'Gelişim',
              actions: [
                RoundIconButton(Icons.ios_share_rounded,
                    tooltip: 'Haftamı paylaş', onTap: () => push(context, const ShareCardScreen())),
              ],
            ),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.45,
              children: [
                _StatTile(Icons.local_fire_department_rounded, AppColors.orange, '${s.streak}', 'gün seri'),
                _StatTile(Icons.schedule_rounded, AppColors.primary, fmtShort(weekTotal), 'son 7 gün'),
                _StatTile(Icons.replay_rounded, AppColors.green, '$totalReviews', 'toplam tekrar'),
                _StatTile(Icons.photo_library_rounded, AppColors.pink, '$totalPhotos', 'fotoğraf'),
              ],
            ),
            const SectionTitle('Soru ve deneme'),
            AppCard(
              onTap: () => push(context, const QuestionsScreen()),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const IconBadge(Icons.quiz_rounded, color: AppColors.violet, size: 44),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Soru takibi', style: tt.titleMedium),
                        Text(
                          s.totalQuestions == 0
                              ? 'Derslere göre doğru oranı ve tahmini puan'
                              : '${s.totalQuestions} soru çözüldü · tahmini puan ve zayıf konular',
                          style: tt.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: p.muted),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              onTap: () => push(context, const ExamListScreen()),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const IconBadge(Icons.assignment_rounded, color: AppColors.primary, size: 44),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Çözdüğüm denemeler', style: tt.titleMedium),
                        Text(
                          s.quizLogs.any((q) => q.isExam)
                              ? 'Son deneme neti ${fmtNet((s.quizLogs.where((q) => q.isExam).toList()..sort((a, b) => a.date.compareTo(b.date))).last.net)} · ders ders netler'
                              : 'Tarih, ders ders netler ve tekrar edilecek konular',
                          style: tt.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: p.muted),
                ],
              ),
            ),
            const SectionTitle('Haftalık çalışma'),
            AppCard(
              padding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
              child: SizedBox(
                height: 180,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(vals[i] == 0 ? '' : fmtShort(vals[i]),
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: p.muted)),
                            const SizedBox(height: 6),
                            Container(
                              height: maxV == 0 ? 6 : 6 + 112 * vals[i] / maxV,
                              margin: const EdgeInsets.symmetric(horizontal: 7),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                color: vals[i] == 0 ? p.surface2 : null,
                                gradient: vals[i] == 0
                                    ? null
                                    : LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: vals[i] >= goal
                                            ? const [AppColors.teal, AppColors.green]
                                            : const [AppColors.primary, AppColors.violet],
                                      ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              DateFormat('E').format(days[i]),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: i == 6 ? FontWeight.w800 : FontWeight.w600,
                                color: i == 6 ? p.text : p.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SectionTitle('Dersler',
                trailingText: allTopics == 0 ? null : '%${(reviewedTopics * 100 / allTopics).round()} kapsam'),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < s.subjects.length; i++) ...[
                    if (i > 0) Divider(indent: 64, color: p.border),
                    _SubjectRow(subject: s.subjects[i], seconds: bySubject[s.subjects[i].id] ?? 0),
                  ],
                ],
              ),
            ),
            if (weak.isNotEmpty) ...[
              const SectionTitle('Zayıf işaretlediklerin'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (final t in weak)
                      ListTile(
                        leading: const Icon(Icons.circle, size: 10, color: AppColors.red),
                        minLeadingWidth: 10,
                        title: Text(t.title),
                        subtitle: Text('${s.subject(t.subjectId)?.name ?? ''} · ${agoText(t)}'),
                        trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
                        onTap: () => push(context, TopicDetailScreen(topicId: t.id)),
                      ),
                  ],
                ),
              ),
            ],
            BadgesSection(serverBadges: context.watch<SocialService>().me?.serverBadges ?? const []),
            if (weak.isEmpty) const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text('Toplam $allTopics konunun $reviewedTopics tanesi en az bir kez tekrar edildi.',
                  style: tt.bodySmall, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(this.icon, this.color, this.value, this.label);
  final IconData icon;
  final Color color;
  final String value, label;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon, color: color, size: 36),
          const Spacer(),
          Text(value, style: tt.headlineSmall),
          Text(label, style: tt.bodySmall),
        ],
      ),
    );
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.subject, required this.seconds});
  final Subject subject;
  final int seconds;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final color = subjectColor(subject.id);
    final total = subject.topics.length;
    final reviewed = subject.topics.where((t) => t.reviewCount > 0).length;
    final v = total == 0 ? 0.0 : reviewed / total;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
      child: Row(
        children: [
          IconBadge(subjectIcon(subject.id), color: color, size: 36),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(subject.name, style: tt.titleSmall)),
                    Text(seconds == 0 ? '%${(v * 100).round()}' : '%${(v * 100).round()} · ${fmtShort(seconds)}',
                        style: tt.labelMedium),
                  ],
                ),
                const SizedBox(height: 7),
                SoftBar(value: v, color: color),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
