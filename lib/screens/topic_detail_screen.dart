import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import '../social/compose_screen.dart';
import 'cards_screen.dart';
import 'questions_screen.dart';

class TopicDetailScreen extends StatelessWidget {
  const TopicDetailScreen({super.key, required this.topicId});
  final String topicId;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final t = s.topic(topicId);
    if (t == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(icon: Icons.search_off_rounded, title: 'Konu bulunamadı'),
      );
    }
    final tt = Theme.of(context).textTheme;
    final sub = s.subject(t.subjectId);
    final color = subjectColor(t.subjectId);
    final photos = t.entries.where((e) => e.isPhoto).toList();

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Paylaş',
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () => push(context, ComposeScreen(topic: t)),
          ),
          IconButton(
            tooltip: 'Yıldızla',
            icon: Icon(t.starred ? Icons.star_rounded : Icons.star_outline_rounded,
                color: t.starred ? AppColors.amber : null, size: 26),
            onPressed: () => s.toggleStar(t),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (v) async {
              if (v == 'rename') {
                final name = await askText(context, title: 'Konu adı', initial: t.title);
                if (name != null) s.renameTopic(t, name);
              } else if (v == 'delete') {
                final ok = await confirmDialog(
                    context, 'Konu silinsin mi?', 'İçindeki tüm not ve fotoğraflar da silinecek.');
                if (ok && context.mounted) {
                  Navigator.pop(context);
                  s.deleteTopic(t);
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Adını değiştir')),
              PopupMenuItem(value: 'delete', child: Text('Konuyu sil')),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addSheet(context, t),
        icon: const Icon(Icons.add_photo_alternate_rounded),
        label: const Text('Ekle'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
        children: [
          if (sub != null)
            Align(
              alignment: Alignment.centerLeft,
              child: PillTag(sub.name, color: color, icon: subjectIcon(sub.id)),
            ),
          const SizedBox(height: 10),
          if (t.section != null) ...[
            Text(t.section!, style: tt.bodySmall),
            const SizedBox(height: 4),
          ],
          Text(t.title, style: tt.headlineMedium),
          const SizedBox(height: 18),
          _ReviewPanel(topic: t),
          TopicCardsSection(topic: t),
          _TopicQuestions(topic: t),
          SectionTitle('Notlar ve fotoğraflar', trailingText: t.entries.isEmpty ? null : '${t.entries.length}'),
          if (t.entries.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 12),
              child: Row(
                children: [
                  Icon(Icons.phone_android_rounded, size: 15, color: context.pal.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Bunlar sadece telefonunda. Telifli kayıtları basılı tutup "Sadece bende kalsın" yap; paylaşımda hiç çıkmaz.',
                      style: tt.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          if (t.entries.isEmpty) _EmptyNotes(onPick: (camera) => _pick(context, t, camera: camera)),
          for (final e in t.entries)
            e.isPhoto
                ? _PhotoCard(
                    topic: t,
                    entry: e,
                    onTap: () => push(context, PhotoViewer(topicId: t.id, initial: photos.indexOf(e))),
                  )
                : _NoteCard(topic: t, entry: e),
        ],
      ),
    );
  }

  void _addSheet(BuildContext context, Topic t) {
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Konuya ekle', style: Theme.of(c).textTheme.titleLarge),
              const SizedBox(height: 16),
              Row(
                children: [
                  _AddOption(
                    icon: Icons.photo_camera_rounded,
                    label: 'Fotoğraf\nçek',
                    color: AppColors.primary,
                    onTap: () {
                      Navigator.pop(c);
                      _pick(context, t, camera: true);
                    },
                  ),
                  const SizedBox(width: 12),
                  _AddOption(
                    icon: Icons.photo_library_rounded,
                    label: 'Galeriden\nseç',
                    color: AppColors.green,
                    onTap: () {
                      Navigator.pop(c);
                      _pick(context, t, camera: false);
                    },
                  ),
                  const SizedBox(width: 12),
                  _AddOption(
                    icon: Icons.edit_note_rounded,
                    label: 'Not\nyaz',
                    color: AppColors.amber,
                    onTap: () async {
                      Navigator.pop(c);
                      final store = context.read<AppStore>();
                      final text = await Navigator.of(context).push<String>(
                        MaterialPageRoute(builder: (_) => const NoteEditor(title: 'Yeni not')),
                      );
                      if (text != null && text.isNotEmpty) store.addText(t, text);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context, Topic t, {required bool camera}) async {
    final store = context.read<AppStore>();
    final messenger = ScaffoldMessenger.of(context);
    final picker = ImagePicker();
    List<XFile> files;
    store.setPendingPhotoTopic(t.id);
    try {
      if (camera) {
        final f = await picker.pickImage(source: ImageSource.camera, imageQuality: 85, maxWidth: 2400);
        files = f == null ? [] : [f];
      } else {
        files = await picker.pickMultiImage(imageQuality: 85, maxWidth: 2400);
      }
    } catch (e) {
      store.setPendingPhotoTopic(null);
      messenger.showSnackBar(const SnackBar(content: Text('Fotoğraf alınamadı. Kamera/galeri iznini kontrol et.')));
      return;
    }
    store.setPendingPhotoTopic(null);
    if (files.isEmpty) return;
    try {
      await store.addPhotos(t, files);
    } catch (e) {
      messenger.showSnackBar(const SnackBar(content: Text('Fotoğraf kaydedilemedi. Telefonda yer olduğundan emin ol.')));
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text('${files.length} fotoğraf eklendi')));
  }
}

/// Bu alt başlığa bağlı soru kayıtlarının özeti.
class _TopicQuestions extends StatelessWidget {
  const _TopicQuestions({required this.topic});
  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tt = Theme.of(context).textTheme;
    final (n, c, w) = s.topicQuestionStats(topic.id);
    final acc = c + w == 0 ? null : c / (c + w);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Soru çözümü',
          trailing: TextButton.icon(
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Kayıt ekle'),
            onPressed: () => showQuizEditor(context, subjectId: topic.subjectId, topicId: topic.id),
          ),
        ),
        AppCard(
          padding: const EdgeInsets.all(16),
          onTap: () => showQuizEditor(context, subjectId: topic.subjectId, topicId: topic.id),
          child: Row(
            children: [
              IconBadge(Icons.quiz_rounded,
                  color: acc == null ? AppColors.violet : (acc < 0.6 ? AppColors.red : AppColors.green), size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  n == 0
                      ? 'Bu alt başlıkta çözdüğün soruları kaydet; doğru oranın düşükse "Zayıf alt başlıklar" listesine girer.'
                      : acc == null
                          ? '$n soru (hepsi boş)'
                          : '$n soru · %${(acc * 100).round()} doğru',
                  style: n == 0 ? tt.bodySmall?.copyWith(height: 1.5) : tt.titleMedium,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AddOption extends StatelessWidget {
  const _AddOption({required this.icon, required this.label, required this.color, required this.onTap});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: 18),
        onTap: onTap,
        child: Column(
          children: [
            IconBadge(icon, color: color, size: 50),
            const SizedBox(height: 10),
            Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleSmall),
          ],
        ),
      ),
    );
  }
}

class _EmptyNotes extends StatelessWidget {
  const _EmptyNotes({required this.onPick});
  final void Function(bool camera) onPick;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        children: [
          const IconBadge(Icons.collections_rounded, color: AppColors.primary, size: 60),
          const SizedBox(height: 14),
          Text('Ezberleyemediklerini buraya koy', style: tt.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text('Kitaptaki tabloların, şemaların fotoğrafını çek ya da kısa notlar yaz. Hepsi tek yerde dursun.',
              style: tt.bodySmall?.copyWith(height: 1.5), textAlign: TextAlign.center),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => onPick(true),
                  icon: const Icon(Icons.photo_camera_rounded, size: 20),
                  label: const Text('Çek'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54)),
                  onPressed: () => onPick(false),
                  icon: const Icon(Icons.photo_library_rounded, size: 20),
                  label: const Text('Galeri'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReviewPanel extends StatelessWidget {
  const _ReviewPanel({required this.topic});
  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final p = context.pal;
    final tt = Theme.of(context).textTheme;
    final t = topic;
    final fmt = DateFormat('d MMM');
    final last = t.lastReviewed;
    final next = t.nextDue;
    final done = t.reviewedToday;

    Widget stat(String label, String value, {Color? color}) => Expanded(
          child: Column(
            children: [
              Text(value, style: tt.titleMedium?.copyWith(color: color)),
              const SizedBox(height: 2),
              Text(label, style: tt.bodySmall),
            ],
          ),
        );
    Widget divider() => Container(width: 1, height: 34, color: p.border);

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              stat('Son tekrar', last == null ? '—' : fmt.format(last)),
              divider(),
              stat('Tekrar', '${t.reviewCount}×'),
              divider(),
              stat('Sıradaki', next == null ? '—' : (t.isDue ? 'Bugün' : fmt.format(next)),
                  color: t.isDue ? AppColors.orange : null),
            ],
          ),
          const SizedBox(height: 18),
          Text('Bu konuda nasılsın?', style: tt.labelMedium),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var lv = 1; lv <= 3; lv++) ...[
                if (lv > 1) const SizedBox(width: 8),
                Expanded(
                  child: _LevelPill(
                    level: lv,
                    selected: t.level == lv,
                    onTap: () => s.setLevel(t, t.level == lv ? 0 : lv),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: done
                ? FilledButton.styleFrom(
                    disabledBackgroundColor: AppColors.green.withAlpha(p.isDark ? 50 : 30),
                    disabledForegroundColor: AppColors.green,
                  )
                : null,
            onPressed: done
                ? null
                : () {
                    if (!s.markReviewed(t)) return;
                    final n = t.nextDue;
                    snack(
                      context,
                      n == null ? 'Tekrar kaydedildi' : 'Kaydedildi · sıradaki ${DateFormat('d MMMM EEEE').format(n)}',
                      action: SnackBarAction(label: 'Geri al', onPressed: () => s.undoReview(t)),
                    );
                  },
            icon: Icon(done ? Icons.check_circle_rounded : Icons.check_rounded),
            label: Text(done ? 'Bugün tekrar edildi' : 'Tekrar ettim'),
          ),
        ],
      ),
    );
  }
}

class _LevelPill extends StatelessWidget {
  const _LevelPill({required this.level, required this.selected, required this.onTap});
  final int level;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = levelColors[level];
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? c.withAlpha(p.isDark ? 50 : 28) : p.surface2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? c : Colors.transparent, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 7),
            Text(levelLabels[level],
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: selected ? c : p.muted)),
          ],
        ),
      ),
    );
  }
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({required this.topic, required this.entry, required this.onTap});
  final Topic topic;
  final Entry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.zero,
      radius: 20,
      onTap: onTap,
      onLongPress: () => _entryMenu(context, topic, entry),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            fit: StackFit.passthrough,
            children: [
              Image.file(
            s.imageFile(entry),
            fit: BoxFit.fitWidth,
            cacheWidth: 1200,
            errorBuilder: (_, __, ___) => SizedBox(
              height: 140,
              child: Center(child: Icon(Icons.broken_image_outlined, size: 40, color: context.pal.muted)),
            ),
              ),
              if (entry.private)
                const Positioned(top: 10, left: 10, child: _LockBadge()),
            ],
          ),
          if (entry.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Text(entry.text, style: Theme.of(context).textTheme.bodyMedium),
            ),
        ],
      ),
    );
  }
}

class _LockBadge extends StatelessWidget {
  const _LockBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: Colors.black.withAlpha(150), borderRadius: BorderRadius.circular(99)),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_rounded, size: 13, color: Colors.white),
          SizedBox(width: 4),
          Text('Sadece bende', style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.topic, required this.entry});
  final Topic topic;
  final Entry entry;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      color: p.note,
      radius: 20,
      padding: const EdgeInsets.all(16),
      onTap: () => _editNote(context, entry),
      onLongPress: () => _entryMenu(context, topic, entry),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.sticky_note_2_rounded, size: 18, color: AppColors.amber),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(entry.text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.55))),
          if (entry.private) ...[
            const SizedBox(width: 8),
            Icon(Icons.lock_rounded, size: 16, color: p.muted),
          ],
        ],
      ),
    );
  }
}

Future<void> _editNote(BuildContext context, Entry e) async {
  final store = context.read<AppStore>();
  final text = await Navigator.of(context).push<String>(
    MaterialPageRoute(builder: (_) => NoteEditor(title: 'Notu düzenle', initial: e.text)),
  );
  if (text != null && text.isNotEmpty) store.updateEntryText(e, text);
}

void _entryMenu(BuildContext context, Topic t, Entry e) {
  final s = context.read<AppStore>();
  final idx = t.entries.indexOf(e);
  showModalBottomSheet<void>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(e.isPhoto ? (e.text.isEmpty ? 'Açıklama ekle' : 'Açıklamayı düzenle') : 'Düzenle'),
            onTap: () async {
              Navigator.pop(c);
              if (e.isPhoto) {
                final v = await askText(context,
                    title: 'Açıklama', initial: e.text, hint: 'Örn. Lizozomal depo hastalıkları tablosu');
                if (v != null) s.updateEntryText(e, v);
              } else {
                await _editNote(context, e);
              }
            },
          ),
          if (e.isPhoto)
            ListTile(
              leading: const Icon(Icons.style_outlined),
              title: const Text('Bu fotoğraftan kart yap'),
              subtitle: const Text('Soruyu sen yaz, cevapta bu fotoğraf çıksın'),
              onTap: () {
                Navigator.pop(c);
                showCardEditor(context, topicId: t.id, imageEntryId: e.id);
              },
            ),
          ListTile(
            leading: Icon(e.private ? Icons.lock_open_rounded : Icons.lock_rounded),
            title: Text(e.private ? 'Paylaşılabilir yap' : 'Sadece bende kalsın'),
            subtitle: Text(e.private
                ? 'Paylaşım ekranında seçilebilir olur'
                : 'Telifli içerikler için: paylaşım ekranında hiç görünmez'),
            onTap: () {
              Navigator.pop(c);
              s.togglePrivate(e);
            },
          ),
          if (idx > 0)
            ListTile(
              leading: const Icon(Icons.arrow_upward_rounded),
              title: const Text('Yukarı taşı'),
              onTap: () {
                Navigator.pop(c);
                s.moveEntry(t, e, -1);
              },
            ),
          if (idx < t.entries.length - 1)
            ListTile(
              leading: const Icon(Icons.arrow_downward_rounded),
              title: const Text('Aşağı taşı'),
              onTap: () {
                Navigator.pop(c);
                s.moveEntry(t, e, 1);
              },
            ),
          ListTile(
            leading: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
            title: const Text('Sil', style: TextStyle(color: AppColors.red)),
            onTap: () async {
              Navigator.pop(c);
              final ok = await confirmDialog(
                  context, e.isPhoto ? 'Fotoğraf silinsin mi?' : 'Not silinsin mi?', 'Bu işlem geri alınamaz.');
              if (ok) s.deleteEntry(t, e);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// Tam ekran not yazma alanı.
class NoteEditor extends StatefulWidget {
  const NoteEditor({super.key, required this.title, this.initial = ''});
  final String title;
  final String initial;

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool get _dirty => _c.text.trim() != widget.initial.trim();

  /// Geri tuşunda yazılanlar sessizce kaybolmasın.
  Future<void> _onBack() async {
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Değişiklikler kaydedilsin mi?'),
        content: const Text('Yazdıkların henüz kaydedilmedi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 'discard'), child: const Text('Kaydetme')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(c, 'save'),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (!mounted || r == null) return;
    Navigator.pop(context, r == 'save' ? _c.text.trim() : null);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, child) => PopScope<String>(
        canPop: !_dirty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _onBack();
        },
        child: child!,
      ),
      child: _scaffold(context),
    );
  }

  Widget _scaffold(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              onPressed: () => Navigator.pop(context, _c.text.trim()),
              child: const Text('Kaydet'),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: TextField(
          controller: _c,
          autofocus: true,
          maxLines: null,
          expands: true,
          textAlignVertical: TextAlignVertical.top,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.6),
          decoration: const InputDecoration(
            hintText: 'Kodlamalar, akılda kalıcı cümleler, tablo özetleri…',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
        ),
      ),
    );
  }
}

/// Fotoğrafları tam ekran, yakınlaştırılabilir şekilde gösterir; sağa-sola kaydırılır.
class PhotoViewer extends StatefulWidget {
  const PhotoViewer({super.key, required this.topicId, required this.initial});
  final String topicId;
  final int initial;

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final PageController _pc = PageController(initialPage: widget.initial < 0 ? 0 : widget.initial);
  late int _index = widget.initial < 0 ? 0 : widget.initial;
  final _tc = TransformationController();
  bool _zoomed = false;

  @override
  void dispose() {
    _pc.dispose();
    _tc.dispose();
    super.dispose();
  }

  void _resetZoom() {
    _tc.value = Matrix4.identity();
    if (_zoomed) setState(() => _zoomed = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final t = s.topic(widget.topicId);
    final photos = t?.entries.where((e) => e.isPhoto).toList() ?? <Entry>[];
    if (photos.isEmpty) {
      return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.image_not_supported_outlined, title: 'Fotoğraf yok'));
    }
    final index = _index >= photos.length ? photos.length - 1 : _index;
    final caption = photos[index].text;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${index + 1} / ${photos.length}'),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pc,
              physics: _zoomed ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(),
              itemCount: photos.length,
              onPageChanged: (i) {
                _tc.value = Matrix4.identity();
                setState(() {
                  _index = i;
                  _zoomed = false;
                });
              },
              itemBuilder: (_, i) => GestureDetector(
                onDoubleTap: _resetZoom,
                child: InteractiveViewer(
                  transformationController: i == index ? _tc : null,
                  minScale: 1,
                  maxScale: 6,
                  onInteractionEnd: (_) {
                    final z = _tc.value.getMaxScaleOnAxis() > 1.01;
                    if (z != _zoomed) setState(() => _zoomed = z);
                  },
                  child: Center(child: Image.file(s.imageFile(photos[i]), fit: BoxFit.contain)),
                ),
              ),
            ),
          ),
          if (caption.isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(caption, style: const TextStyle(color: Colors.white)),
              ),
            ),
        ],
      ),
    );
  }
}
