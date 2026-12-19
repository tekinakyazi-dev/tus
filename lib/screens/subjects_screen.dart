import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'backup_screen.dart';
import 'daily_screen.dart';
import 'review_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';
import 'topics_screen.dart';

class SubjectsScreen extends StatelessWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final now = DateTime.now();
    final h = now.hour;
    final greet = h < 5
        ? 'İyi geceler'
        : h < 12
            ? 'Günaydın'
            : h < 18
                ? 'İyi çalışmalar'
                : 'İyi akşamlar';
    final temel = s.subjects.where((x) => x.group == 'temel').toList();
    final klinik = s.subjects.where((x) => x.group == 'klinik').toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            PageHeader(
              subtitle: DateFormat('d MMMM, EEEE').format(now),
              title: greet,
              actions: [
                RoundIconButton(Icons.search_rounded,
                    tooltip: 'Ara', onTap: () => push(context, const SearchScreen())),
                RoundIconButton(Icons.tune_rounded,
                    tooltip: 'Ayarlar', onTap: () => push(context, const SettingsScreen())),
              ],
            ),
            const _HeroCard(),
            const SizedBox(height: 12),
            const _ReviewBanner(),
            const _DailyBanner(),
            if (backupOverdue(s)) const _BackupBanner(),
            SectionTitle('Temel Bilimler', trailingText: '${temel.length} ders'),
            _SubjectGrid(subjects: temel),
            SectionTitle('Klinik Bilimler', trailingText: '${klinik.length} ders'),
            _SubjectGrid(subjects: klinik),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final exam = s.daysToExam;
    final today = s.secondsOn(DateTime.now());
    final goal = s.settings.dailyGoalMin * 60;
    final pct = clamp01(today / goal);

    Widget pill(IconData icon, String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: Colors.white.withAlpha(40), borderRadius: BorderRadius.circular(99)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: Colors.white),
              const SizedBox(width: 5),
              Text(text, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ],
          ),
        );

    return AppCard(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(20, 20, 16, 20),
      gradient: const LinearGradient(
        colors: AppColors.heroGradient,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      onTap: exam == null ? () => push(context, const SettingsScreen()) : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exam == null ? 'Sınav tarihini ekle' : "TUS'a kalan",
                  style: TextStyle(color: Colors.white.withAlpha(200), fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  exam == null ? 'Geri sayımı başlat' : (exam == 0 ? 'Bugün!' : '$exam gün'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: exam == null ? 22 : 36,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    pill(Icons.local_fire_department_rounded, '${s.streak} gün seri'),
                    pill(Icons.schedule_rounded, today == 0 ? 'Bugün 0 dk' : 'Bugün ${fmtDur(today)}'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ProgressRing(
            value: pct,
            size: 96,
            stroke: 10,
            color: Colors.white,
            track: Colors.white.withAlpha(50),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('%${(pct * 100).round()}',
                    style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
                Text('hedef', style: TextStyle(color: Colors.white.withAlpha(190), fontSize: 11.5, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewBanner extends StatelessWidget {
  const _ReviewBanner();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tt = Theme.of(context).textTheme;
    final due = s.dueTopics();
    final stale = s.staleTopics();
    final cardsDue = s.dueCards().length;
    final sub = cardsDue > 0 && due.isEmpty
        ? '$cardsDue bilgi kartı seni bekliyor'
        : due.isNotEmpty
        ? due.take(3).map((t) => t.title).join(', ')
        : stale.isNotEmpty
            ? '${stale.length} konuya ${s.settings.staleDays}+ gündür bakılmadı'
            : 'Not ekledikçe konular burada sırayla karşına çıkar';

    return AppCard(
      onTap: () => push(context, const ReviewScreen()),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const IconBadge(Icons.replay_rounded, color: AppColors.orange, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  due.isEmpty && cardsDue == 0
                      ? 'Bugün tekrar yok'
                      : '${[if (due.isNotEmpty) '${due.length} konu', if (cardsDue > 0) '$cardsDue kart'].join(' · ')} bekliyor',
                  style: tt.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(sub, style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.pal.muted),
        ],
      ),
    );
  }
}

class _DailyBanner extends StatelessWidget {
  const _DailyBanner();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tt = Theme.of(context).textTheme;
    final items = s.dailyItems();
    if (items.isEmpty) return const SizedBox.shrink();
    final done = items.where(s.isDailyDone).length;
    final finished = done >= items.length;
    return AppCard(
      margin: const EdgeInsets.only(top: 12),
      onTap: () => push(context, const DailyScreen()),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconBadge(finished ? Icons.task_alt_rounded : Icons.lightbulb_rounded,
              color: finished ? AppColors.green : AppColors.amber, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(finished ? 'Günün soruları bitti' : 'Günün soruları · $done/${items.length}', style: tt.titleMedium),
                const SizedBox(height: 2),
                Text(finished ? 'Yarın yeni sorular gelir' : 'Kendi kartlarından ve notlarından',
                    style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.pal.muted),
        ],
      ),
    );
  }
}

class _BackupBanner extends StatelessWidget {
  const _BackupBanner();

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final tt = Theme.of(context).textTheme;
    return AppCard(
      margin: const EdgeInsets.only(top: 12),
      onTap: () => push(context, const BackupScreen()),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const IconBadge(Icons.backup_rounded, color: AppColors.primary, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Notlarını yedekle', style: tt.titleMedium),
                const SizedBox(height: 2),
                Text('${lastBackupText(s)}. Telefon değişirse notların gitmesin.',
                    style: tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.pal.muted),
        ],
      ),
    );
  }
}

class _SubjectGrid extends StatelessWidget {
  const _SubjectGrid({required this.subjects});
  final List<Subject> subjects;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 152,
      ),
      itemCount: subjects.length,
      itemBuilder: (_, i) => _SubjectCard(subject: subjects[i]),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({required this.subject});
  final Subject subject;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final total = subject.topics.length;
    final reviewed = subject.topics.where((t) => t.reviewCount > 0).length;
    final photos = subject.topics.fold<int>(0, (a, t) => a + t.photoCount);
    final dueN = subject.topics.where((t) => t.isDue).length;
    final color = subjectColor(subject.id);

    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => push(context, TopicsScreen(subjectId: subject.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBadge(subjectIcon(subject.id), color: color, size: 42),
              const Spacer(),
              if (dueN > 0) PillTag('$dueN', color: AppColors.orange, icon: Icons.replay_rounded),
            ],
          ),
          const Spacer(),
          Text(subject.name, style: tt.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(
            '$reviewed/$total konu${photos > 0 ? ' · $photos foto' : ''}',
            style: tt.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          SoftBar(value: total == 0 ? 0 : reviewed / total, color: color),
        ],
      ),
    );
  }
}
