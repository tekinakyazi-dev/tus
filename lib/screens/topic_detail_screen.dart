import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../widgets.dart';

class TopicDetailScreen extends StatelessWidget {
  const TopicDetailScreen({super.key, required this.topicId});
  final String topicId;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final t = s.topic(topicId);
    if (t == null) {
      return Scaffold(appBar: AppBar(), body: const EmptyHint(icon: Icons.search_off, text: 'Konu bulunamadı.'));
    }
    final sub = s.subject(t.subjectId);
    final photos = t.entries.where((e) => e.isPhoto).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.title, overflow: TextOverflow.ellipsis),
            if (sub != null) Text(sub.name, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Yıldızla',
            icon: Icon(t.starred ? Icons.star : Icons.star_border, color: t.starred ? Colors.amber : null),
            onPressed: () => s.toggleStar(t),
          ),
          PopupMenuButton<String>(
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
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addSheet(context, t),
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('Ekle'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
        children: [
          _ReviewPanel(topic: t),
          const SizedBox(height: 8),
          if (t.entries.isEmpty)
            const EmptyHint(
              icon: Icons.photo_library_outlined,
              text: 'Ezberleyemediğin tabloların, şemaların fotoğrafını\nya da kısa notlarını buraya ekle.\n'
                  'Hepsi tek yerde dursun.',
            ),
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
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Fotoğraf çek'),
              subtitle: const Text('Kitaptaki tabloyu hemen çek'),
              onTap: () {
                Navigator.pop(c);
                _pick(context, t, camera: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeriden seç'),
              subtitle: const Text('Birden fazla fotoğraf seçebilirsin'),
              onTap: () {
                Navigator.pop(c);
                _pick(context, t, camera: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_note),
              title: const Text('Not yaz'),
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
      ),
    );
  }

  Future<void> _pick(BuildContext context, Topic t, {required bool camera}) async {
    final store = context.read<AppStore>();
    final messenger = ScaffoldMessenger.of(context);
    final picker = ImagePicker();
    List<XFile> files;
    try {
      if (camera) {
        final f = await picker.pickImage(source: ImageSource.camera, imageQuality: 85, maxWidth: 2400);
        files = f == null ? [] : [f];
      } else {
        files = await picker.pickMultiImage(imageQuality: 85, maxWidth: 2400);
      }
    } catch (e) {
      messenger.showSnackBar(const SnackBar(content: Text('Fotoğraf alınamadı. Kamera/galeri iznini kontrol et.')));
      return;
    }
    if (files.isEmpty) return;
    await store.addPhotos(t, files);
    messenger.showSnackBar(SnackBar(content: Text('${files.length} fotoğraf eklendi')));
  }
}

class _ReviewPanel extends StatelessWidget {
  const _ReviewPanel({required this.topic});
  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final t = topic;
    final fmt = DateFormat('d MMM');
    final last = t.lastReviewed;
    final next = t.nextDue;

    Widget stat(String label, String value) => Expanded(
          child: Column(
            children: [
              Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                stat('Son tekrar', last == null ? '—' : fmt.format(last)),
                stat('Tekrar', '${t.reviewCount}×'),
                stat('Sıradaki', next == null ? '—' : (t.isDue ? 'Bugün' : fmt.format(next))),
              ],
            ),
            const SizedBox(height: 14),
            Text('Bu konuda kendini nasıl hissediyorsun?', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 6),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 1, label: Text('Zayıf')),
                ButtonSegment(value: 2, label: Text('Orta')),
                ButtonSegment(value: 3, label: Text('İyi')),
              ],
              selected: t.level == 0 ? <int>{} : {t.level},
              emptySelectionAllowed: true,
              showSelectedIcon: false,
              onSelectionChanged: (v) => s.setLevel(t, v.isEmpty ? 0 : v.first),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: t.reviewedToday
                  ? null
                  : () {
                      if (!s.markReviewed(t)) return;
                      final n = t.nextDue;
                      snack(
                        context,
                        n == null ? 'Tekrar kaydedildi' : 'Tekrar kaydedildi. Sıradaki: ${DateFormat('d MMMM EEEE').format(n)}',
                        action: SnackBarAction(label: 'Geri al', onPressed: () => s.undoReview(t)),
                      );
                    },
              icon: Icon(t.reviewedToday ? Icons.check_circle : Icons.check_circle_outline),
              label: Text(t.reviewedToday ? 'Bugün tekrar edildi' : 'Tekrar ettim'),
            ),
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
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: () => _entryMenu(context, topic, entry),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Image.file(
              s.imageFile(entry),
              fit: BoxFit.fitWidth,
              cacheWidth: 1200,
              errorBuilder: (_, __, ___) => const SizedBox(
                height: 120,
                child: Center(child: Icon(Icons.broken_image_outlined, size: 40)),
              ),
            ),
            if (entry.text.isNotEmpty)
              Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 12), child: Text(entry.text)),
          ],
        ),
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
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: cs.secondaryContainer.withAlpha(120),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _editNote(context, entry),
        onLongPress: () => _entryMenu(context, topic, entry),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.sticky_note_2_outlined, size: 20, color: cs.secondary),
              const SizedBox(width: 10),
              Expanded(child: Text(entry.text, style: const TextStyle(height: 1.4))),
            ],
          ),
        ),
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
    showDragHandle: true,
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
                final v = await askText(context, title: 'Açıklama', initial: e.text, hint: 'Örn. Lizozomal depo hastalıkları tablosu');
                if (v != null) s.updateEntryText(e, v);
              } else {
                await _editNote(context, e);
              }
            },
          ),
          if (idx > 0)
            ListTile(
              leading: const Icon(Icons.arrow_upward),
              title: const Text('Yukarı taşı'),
              onTap: () {
                Navigator.pop(c);
                s.moveEntry(t, e, -1);
              },
            ),
          if (idx < t.entries.length - 1)
            ListTile(
              leading: const Icon(Icons.arrow_downward),
              title: const Text('Aşağı taşı'),
              onTap: () {
                Navigator.pop(c);
                s.moveEntry(t, e, 1);
              },
            ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Sil'),
            onTap: () async {
              Navigator.pop(c);
              final ok = await confirmDialog(context, e.isPhoto ? 'Fotoğraf silinsin mi?' : 'Not silinsin mi?',
                  'Bu işlem geri alınamaz.');
              if (ok) s.deleteEntry(t, e);
            },
          ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, _c.text.trim()), child: const Text('Kaydet')),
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
          decoration: const InputDecoration(
            hintText: 'Kodlamalar, akılda kalıcı cümleler, tablo özetleri…',
            border: InputBorder.none,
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
      return Scaffold(appBar: AppBar(), body: const EmptyHint(icon: Icons.image_not_supported_outlined, text: 'Fotoğraf yok'));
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
