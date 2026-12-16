import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'badges.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

/// Rozet şeridi (profilde).
class BadgeStrip extends StatelessWidget {
  const BadgeStrip({super.key, required this.ids});
  final List<String> ids;

  @override
  Widget build(BuildContext context) {
    final list = [for (final b in badgeCatalog) if (ids.contains(b.id)) b];
    if (list.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) => GestureDetector(
          onTap: () => showBadge(context, list[i], earned: true),
          child: PillTag(list[i].title, color: list[i].color, icon: list[i].icon),
        ),
      ),
    );
  }
}

void showBadge(BuildContext context, BadgeInfo b, {required bool earned}) {
  showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Opacity(opacity: earned ? 1 : 0.35, child: IconBadge(b.icon, color: b.color, size: 84, filled: earned)),
          const SizedBox(height: 16),
          Text(b.title, style: Theme.of(c).textTheme.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(b.desc, style: Theme.of(c).textTheme.bodyMedium, textAlign: TextAlign.center),
          if (!earned) ...[
            const SizedBox(height: 8),
            Text('Henüz kazanılmadı', style: Theme.of(c).textTheme.bodySmall),
          ],
        ],
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Tamam'))],
    ),
  );
}

/// Yeni rozet kutlaması.
void celebrateBadges(BuildContext context, List<String> ids) {
  final list = [for (final id in ids) badgeById(id)].whereType<BadgeInfo>().toList();
  if (list.isEmpty) return;
  showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Text('Yeni rozet!', style: Theme.of(c).textTheme.labelSmall),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [for (final b in list) IconBadge(b.icon, color: b.color, size: 76, filled: true)],
          ),
          const SizedBox(height: 16),
          for (final b in list) ...[
            Text(b.title, style: Theme.of(c).textTheme.titleLarge, textAlign: TextAlign.center),
            Text(b.desc, style: Theme.of(c).textTheme.bodySmall, textAlign: TextAlign.center),
            const SizedBox(height: 8),
          ],
        ],
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Harika'))],
    ),
  );
}

/// İstatistik sayfasındaki rozet + dondurma bölümü.
class BadgesSection extends StatelessWidget {
  const BadgesSection({super.key, this.serverBadges = const []});
  final List<String> serverBadges;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tt = Theme.of(context).textTheme;
    final earned = {...s.earnedBadges.keys, ...serverBadges};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Rozetler', trailingText: '${earned.length}/${badgeCatalog.length}'),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const IconBadge(Icons.ac_unit_rounded, color: Color(0xFF3BA9F5), size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Seri dondurma: ${s.freezes}/2', style: tt.titleMedium),
                    Text('Bir gün çalışamazsan serin bozulmaz. Her 7 günlük seride bir hak kazanırsın.',
                        style: tt.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.78,
          children: [
            for (final b in badgeCatalog)
              GestureDetector(
                onTap: () => showBadge(context, b, earned: earned.contains(b.id)),
                child: Column(
                  children: [
                    Opacity(
                      opacity: earned.contains(b.id) ? 1 : 0.3,
                      child: IconBadge(b.icon, color: b.color, size: 56, filled: earned.contains(b.id)),
                    ),
                    const SizedBox(height: 6),
                    Text(b.title,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        style: tt.labelMedium?.copyWith(
                            fontSize: 11.5, color: earned.contains(b.id) ? context.pal.text : context.pal.muted)),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

