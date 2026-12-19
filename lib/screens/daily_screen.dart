import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'topic_detail_screen.dart';

/// Günün soruları: kendi kartların ve notlarından her gün en fazla 10 soru.
class DailyScreen extends StatefulWidget {
  const DailyScreen({super.key});

  @override
  State<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends State<DailyScreen> {
  late final List<DailyItem> _items = context.read<AppStore>().dailyItems();
  bool _shown = false;
  int _right = 0, _missed = 0;

  DailyItem? get _current {
    final s = context.read<AppStore>();
    for (final i in _items) {
      if (!s.isDailyDone(i)) return i;
    }
    return null;
  }

  void _answer(DailyItem i, bool ok) {
    HapticFeedback.selectionClick();
    context.read<AppStore>().answerDaily(i, ok);
    setState(() {
      _shown = false;
      ok ? _right++ : _missed++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tt = Theme.of(context).textTheme;
    final p = context.pal;
    final cur = _current;
    final done = _items.where(s.isDailyDone).length;

    Widget body;
    if (_items.isEmpty) {
      body = const EmptyState(
        icon: Icons.lightbulb_outline_rounded,
        title: 'Bugün soru çıkaracak not yok',
        text: 'Konulara not yazdıkça, fotoğraflara açıklama ekledikçe ya da bilgi kartı yaptıkça her gün buradan '
            'kendini yoklarsın.',
      );
    } else if (cur == null) {
      body = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const IconBadge(Icons.celebration_rounded, color: AppColors.green, size: 80),
          const SizedBox(height: 18),
          Text('Günün soruları bitti', style: tt.headlineMedium, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          if (_right + _missed > 0) Text('Hatırladığın $_right · Hatırlayamadığın $_missed', style: tt.bodyMedium),
          const SizedBox(height: 6),
          Text('Yarın yeni sorular gelir.', style: tt.bodySmall),
          const SizedBox(height: 26),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Bitti')),
          ),
        ],
      );
    } else {
      final sub = s.subject(cur.topic.subjectId);
      final isCard = cur.card != null;
      final e = cur.entry;
      final question = isCard
          ? cur.card!.front
          : e!.isPhoto
              ? 'Bu tabloyu ya da şemayı hatırla: ${e.text}'
              : 'Bu konuda yazdığın notu hatırla.';
      Widget answer() {
        if (isCard) {
          final img = s.entryById(cur.card!.imageEntryId);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (cur.card!.back.isNotEmpty) Text(cur.card!.back, style: tt.bodyLarge?.copyWith(height: 1.5)),
              if (img != null && img.isPhoto) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.file(s.imageFile(img), fit: BoxFit.fitWidth, cacheWidth: 1200),
                ),
              ],
            ],
          );
        }
        if (e!.isPhoto) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.file(
              s.imageFile(e),
              fit: BoxFit.fitWidth,
              cacheWidth: 1200,
              errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, size: 40),
            ),
          );
        }
        return Text(e.text, style: tt.bodyLarge?.copyWith(height: 1.55));
      }

      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: SoftBar(value: done / _items.length, color: AppColors.amber, height: 8)),
              const SizedBox(width: 12),
              Text('${done + 1}/${_items.length}', style: tt.labelMedium),
            ],
          ),
          const SizedBox(height: 18),
          Expanded(
            child: AppCard(
              padding: const EdgeInsets.all(20),
              child: ListView(
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (sub != null) PillTag(sub.name, color: subjectColor(sub.id), icon: subjectIcon(sub.id)),
                      PillTag(isCard ? 'Kart' : 'Not', color: isCard ? AppColors.pink : AppColors.amber),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (cur.topic.section != null) Text(cur.topic.section!, style: tt.bodySmall),
                  Text(cur.topic.title, style: tt.titleLarge),
                  const SizedBox(height: 14),
                  Text(question, style: tt.titleMedium?.copyWith(height: 1.45)),
                  const SizedBox(height: 18),
                  if (_shown) ...[
                    Divider(color: p.border),
                    const SizedBox(height: 12),
                    answer(),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => push(context, TopicDetailScreen(topicId: cur.topic.id)),
                        child: const Text('Konuyu aç'),
                      ),
                    ),
                  ] else
                    Text('Önce aklından cevapla, sonra cevabı göster.', style: tt.bodySmall),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (!_shown)
            FilledButton.icon(
              onPressed: () => setState(() => _shown = true),
              icon: const Icon(Icons.visibility_rounded),
              label: const Text('Cevabı göster'),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54)),
                    onPressed: () => _answer(cur, false),
                    child: const Text('Hatırlayamadım'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(onPressed: () => _answer(cur, true), child: const Text('Hatırladım')),
                ),
              ],
            ),
          if (_shown && !isCard)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Hatırlayamadığın konuyu "Zayıf" işaretlerim, daha sık karşına çıkar.',
                  style: tt.bodySmall, textAlign: TextAlign.center),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Günün soruları')),
      body: SafeArea(
        child: Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 20), child: body),
      ),
    );
  }
}

/// Plan sekmesindeki "Günün soruları" kartı.
class DailyBanner extends StatelessWidget {
  const DailyBanner({super.key});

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
