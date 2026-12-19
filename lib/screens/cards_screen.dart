import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';

/// Konu sayfasındaki "Bilgi kartları" bölümü.
class TopicCardsSection extends StatelessWidget {
  const TopicCardsSection({super.key, required this.topic});
  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tt = Theme.of(context).textTheme;
    final p = context.pal;
    final cards = s.cardsFor(topic.id);
    final due = cards.where((c) => c.isDue).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Bilgi kartları',
          trailing: TextButton.icon(
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Kart ekle'),
            onPressed: () => showCardEditor(context, topicId: topic.id),
          ),
        ),
        if (cards.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(16),
            onTap: () => showCardEditor(context, topicId: topic.id),
            child: Row(
              children: [
                const IconBadge(Icons.style_rounded, color: AppColors.pink, size: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'Kendine soru sor: ön yüze soru, arka yüze cevap. Bir fotoğrafa basılı tutup "Bu fotoğraftan kart yap" da diyebilirsin.',
                    style: tt.bodySmall?.copyWith(height: 1.5),
                  ),
                ),
              ],
            ),
          )
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                  child: Row(
                    children: [
                      const IconBadge(Icons.style_rounded, color: AppColors.pink, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${cards.length} kart', style: tt.titleMedium),
                            Text(due.isEmpty ? 'Bugün çalışılacak kart yok' : '${due.length} kartın zamanı geldi',
                                style: tt.bodySmall),
                          ],
                        ),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 18)),
                        onPressed: () => push(context, CardStudyScreen(cards: due.isEmpty ? cards : due, title: topic.title)),
                        child: Text(due.isEmpty ? 'Hepsini çalış' : 'Çalış'),
                      ),
                    ],
                  ),
                ),
                for (final c in cards) ...[
                  Divider(height: 1, color: p.border),
                  ListTile(
                    dense: true,
                    leading: Icon(c.imageEntryId != null ? Icons.image_outlined : Icons.help_outline_rounded,
                        size: 20, color: p.muted),
                    title: Text(c.front, maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: c.isDue ? const PillTag('Bugün', color: AppColors.pink) : null,
                    onTap: () => showCardEditor(context, topicId: topic.id, card: c),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Kart ekle/düzenle.
Future<void> showCardEditor(BuildContext context, {required String topicId, Flashcard? card, String? imageEntryId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _CardEditor(topicId: topicId, card: card, imageEntryId: imageEntryId ?? card?.imageEntryId),
  );
}

class _CardEditor extends StatefulWidget {
  const _CardEditor({required this.topicId, this.card, this.imageEntryId});
  final String topicId;
  final Flashcard? card;
  final String? imageEntryId;

  @override
  State<_CardEditor> createState() => _CardEditorState();
}

class _CardEditorState extends State<_CardEditor> {
  late final _front = TextEditingController(text: widget.card?.front ?? '');
  late final _back = TextEditingController(text: widget.card?.back ?? '');

  @override
  void dispose() {
    _front.dispose();
    _back.dispose();
    super.dispose();
  }

  void _save() {
    final s = context.read<AppStore>();
    final f = _front.text.trim();
    final b = _back.text.trim();
    if (f.isEmpty || (b.isEmpty && widget.imageEntryId == null)) {
      snack(context, 'Soru ve cevap yaz');
      return;
    }
    if (widget.card == null) {
      s.addCard(Flashcard(id: newId(), topicId: widget.topicId, front: f, back: b, imageEntryId: widget.imageEntryId));
    } else {
      s.updateCard(widget.card!, front: f, back: b);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final tt = Theme.of(context).textTheme;
    final img = s.entryById(widget.imageEntryId);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(widget.card == null ? 'Yeni kart' : 'Kartı düzenle', style: tt.titleLarge)),
                if (widget.card != null)
                  IconButton(
                    tooltip: 'Kartı sil',
                    icon: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
                    onPressed: () async {
                      final ok = await confirmDialog(context, 'Kart silinsin mi?', 'Bu işlem geri alınamaz.');
                      if (!ok || !context.mounted) return;
                      s.deleteCard(widget.card!);
                      Navigator.pop(context);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Ön yüz (soru)', style: tt.labelMedium),
            const SizedBox(height: 8),
            TextField(
              controller: _front,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Örn. Kiraz kırmızısı makula + HSM?'),
            ),
            const SizedBox(height: 14),
            Text(img != null ? 'Arka yüz: fotoğraf + isteğe bağlı not' : 'Arka yüz (cevap)', style: tt.labelMedium),
            const SizedBox(height: 8),
            if (img != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.file(s.imageFile(img), height: 140, fit: BoxFit.cover, cacheWidth: 600),
                ),
              ),
            TextField(
              controller: _back,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Örn. Niemann-Pick (sfingomiyelinaz)'),
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: _save, child: Text(widget.card == null ? 'Kartı ekle' : 'Kaydet')),
          ],
        ),
      ),
    );
  }
}

/// Kartlarla çalışma: dokun çevir, kendini değerlendir.
class CardStudyScreen extends StatefulWidget {
  const CardStudyScreen({super.key, required this.cards, this.title = 'Bilgi kartları'});
  final List<Flashcard> cards;
  final String title;

  @override
  State<CardStudyScreen> createState() => _CardStudyScreenState();
}

class _CardStudyScreenState extends State<CardStudyScreen> {
  late final List<Flashcard> _queue = [...widget.cards]..shuffle(math.Random());
  int _i = 0;
  bool _flipped = false;
  final _results = [0, 0, 0];

  void _rate(int r) {
    HapticFeedback.selectionClick();
    context.read<AppStore>().rateCard(_queue[_i], r);
    setState(() {
      _results[r]++;
      if (r == 0) _queue.add(_queue[_i]); // bilinemeyen kart sona tekrar eklenir
      _i++;
      _flipped = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final p = context.pal;
    final done = _i >= _queue.length;

    return Scaffold(
      appBar: AppBar(title: Text(widget.title, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: done
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const IconBadge(Icons.celebration_rounded, color: AppColors.green, size: 80),
                    const SizedBox(height: 18),
                    Text('Tamamlandı', style: tt.headlineMedium),
                    const SizedBox(height: 8),
                    Text('Bildim ${_results[2]} · Zor ${_results[1]} · Bilemedim ${_results[0]}', style: tt.bodyMedium),
                    const SizedBox(height: 6),
                    Text('Kartlar bir sonraki tekrar gününe göre sıraya kondu.', style: tt.bodySmall),
                    const SizedBox(height: 26),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Bitti')),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: SoftBar(value: _i / _queue.length, color: AppColors.pink, height: 8)),
                        const SizedBox(width: 12),
                        Text('${_i + 1}/${_queue.length}', style: tt.labelMedium),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _flipped = !_flipped),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 320),
                          transitionBuilder: (child, anim) {
                            final rot = Tween(begin: math.pi / 2, end: 0.0).animate(anim);
                            return AnimatedBuilder(
                              animation: rot,
                              child: child,
                              builder: (_, c) => Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..setEntry(3, 2, 0.001)
                                  ..rotateY(rot.value),
                                child: c,
                              ),
                            );
                          },
                          child: _CardFace(
                            key: ValueKey('${_queue[_i].id}-$_i-$_flipped'),
                            card: _queue[_i],
                            back: _flipped,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (!_flipped)
                      FilledButton.icon(
                        onPressed: () => setState(() => _flipped = true),
                        icon: const Icon(Icons.flip_rounded),
                        label: const Text('Cevabı göster'),
                      )
                    else
                      Row(
                        children: [
                          _RateBtn(label: 'Bilemedim', color: AppColors.red, onTap: () => _rate(0)),
                          const SizedBox(width: 10),
                          _RateBtn(label: 'Zor', color: AppColors.amber, onTap: () => _rate(1)),
                          const SizedBox(width: 10),
                          _RateBtn(label: 'Bildim', color: AppColors.green, onTap: () => _rate(2)),
                        ],
                      ),
                    const SizedBox(height: 6),
                    Text(_flipped ? 'Dürüst ol: aralıklar buna göre ayarlanır' : 'Karta dokunarak da çevirebilirsin',
                        textAlign: TextAlign.center, style: tt.bodySmall?.copyWith(color: p.muted)),
                  ],
                ),
        ),
      ),
    );
  }
}

class _CardFace extends StatelessWidget {
  const _CardFace({super.key, required this.card, required this.back});
  final Flashcard card;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final tt = Theme.of(context).textTheme;
    final topic = s.topic(card.topicId);
    final img = back ? s.entryById(card.imageEntryId) : null;
    return AppCard(
      radius: 28,
      color: back ? context.pal.note : null,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (topic != null) PillTag(topic.title, color: subjectColor(topic.subjectId), icon: subjectIcon(topic.subjectId)),
              const Spacer(),
              Text(back ? 'CEVAP' : 'SORU', style: tt.labelSmall),
            ],
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    if (img != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.file(s.imageFile(img), fit: BoxFit.contain, cacheWidth: 1200),
                        ),
                      ),
                    Text(
                      back ? card.back : card.front,
                      textAlign: TextAlign.center,
                      style: back ? tt.titleLarge?.copyWith(height: 1.4) : tt.headlineSmall?.copyWith(height: 1.3),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RateBtn extends StatelessWidget {
  const _RateBtn({required this.label, required this.color, required this.onTap});
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white),
        onPressed: onTap,
        child: Text(label),
      ),
    );
  }
}
