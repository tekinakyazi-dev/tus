import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'social_service.dart';
import 'social_widgets.dart';
import 'terms_screen.dart';

/// Yeni paylaşım. Bir konudan açılırsa o konunun notları/fotoğrafları seçilebilir gelir.
class ComposeScreen extends StatefulWidget {
  const ComposeScreen({super.key, this.topic});
  final Topic? topic;

  @override
  State<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends State<ComposeScreen> {
  late String? _subjectId = widget.topic?.subjectId;
  late final _topic = TextEditingController(text: widget.topic?.title ?? '');
  final _body = TextEditingController();
  final List<File> _photos = [];
  final Set<String> _pickedEntries = {};
  bool _rights = false;
  bool _sending = false;
  String? _progress;

  @override
  void dispose() {
    _topic.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _add(bool camera) async {
    final picker = ImagePicker();
    try {
      if (camera) {
        final f = await picker.pickImage(source: ImageSource.camera, imageQuality: 82, maxWidth: 2000);
        if (f != null) setState(() => _photos.add(File(f.path)));
      } else {
        final fs = await picker.pickMultiImage(imageQuality: 82, maxWidth: 2000);
        setState(() => _photos.addAll(fs.map((f) => File(f.path))));
      }
    } catch (_) {
      if (mounted) snack(context, 'Fotoğraf alınamadı');
    }
  }

  Future<void> _send() async {
    final store = context.read<AppStore>();
    final svc = context.read<SocialService>();
    final t = widget.topic;
    final notes = <String>[];
    final photos = <File>[];
    if (t != null) {
      for (final e in t.entries) {
        if (!_pickedEntries.contains(e.id) || e.private) continue;
        if (e.isPhoto) {
          photos.add(store.imageFile(e));
        } else {
          notes.add(e.text);
        }
      }
    }
    photos.addAll(_photos);
    final body = [_body.text.trim(), ...notes].where((x) => x.isNotEmpty).join('\n\n');
    if (!_rights) {
      snack(context, 'Paylaşmadan önce içerik beyanını onayla');
      return;
    }
    if (body.isEmpty && photos.isEmpty) {
      snack(context, 'Bir fotoğraf ya da yazı ekle');
      return;
    }
    if (photos.length > 10) {
      snack(context, 'En fazla 10 fotoğraf paylaşabilirsin');
      return;
    }
    setState(() {
      _sending = true;
      _progress = photos.isEmpty ? 'Paylaşılıyor…' : 'Fotoğraflar yükleniyor 0/${photos.length}';
    });
    try {
      await svc.createPost(
        subjectId: _subjectId,
        topicTitle: _topic.text.trim(),
        body: body.length > 4000 ? body.substring(0, 4000) : body,
        photos: photos,
        onProgress: (d, n) {
          if (mounted) setState(() => _progress = 'Fotoğraflar yükleniyor $d/$n');
        },
      );
      if (!mounted) return;
      snack(context, 'Paylaşıldı');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        snack(context, socialError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.watch<SocialService>();
    final store = context.read<AppStore>();
    final tt = Theme.of(context).textTheme;
    final p = context.pal;

    if (!svc.signedIn) {
      return Scaffold(
        appBar: AppBar(),
        body: const Padding(
          padding: EdgeInsets.all(20),
          child: SignInPrompt(
            title: 'Paylaşmak için giriş yap',
            text: 'Hesabın olunca bu konuyu takipçilerinle paylaşabilirsin.',
          ),
        ),
      );
    }

    if (svc.needsTerms) {
      return Scaffold(
        appBar: AppBar(),
        body: const SingleChildScrollView(padding: EdgeInsets.all(20), child: TermsGate()),
      );
    }

    Widget label(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
          child: Text(t, style: tt.labelMedium),
        );

    final all = widget.topic?.entries ?? const <Entry>[];
    final entries = all.where((e) => !e.private).toList();
    final privateCount = all.length - entries.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yeni paylaşım'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              onPressed: _sending || !_rights ? null : _send,
              child: const Text('Paylaş'),
            ),
          ),
        ],
      ),
      body: AbsorbPointer(
        absorbing: _sending,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
          children: [
            if (_sending)
              AppCard(
                color: AppColors.primary.withAlpha(p.isDark ? 40 : 18),
                border: false,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)),
                    const SizedBox(width: 12),
                    Text(_progress ?? '', style: tt.titleSmall),
                  ],
                ),
              ),
            TextField(
              controller: _body,
              minLines: 3,
              maxLines: 8,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Ne paylaşıyorsun? Örn. "Lizozomal depo hastalıkları — bu tablo hayat kurtarır"',
              ),
            ),
            if (privateCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(Icons.lock_rounded, size: 15, color: p.muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('$privateCount kayıt "sadece bende" olarak işaretli, burada gösterilmiyor',
                          style: tt.bodySmall),
                    ),
                  ],
                ),
              ),
            if (entries.isNotEmpty) ...[
              label('Defterinden seç'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in entries)
                    GestureDetector(
                      onTap: () => setState(() {
                        _pickedEntries.contains(e.id) ? _pickedEntries.remove(e.id) : _pickedEntries.add(e.id);
                      }),
                      child: _EntryChip(entry: e, file: e.isPhoto ? store.imageFile(e) : null, selected: _pickedEntries.contains(e.id)),
                    ),
                ],
              ),
            ],
            label('Fotoğraf ekle'),
            SizedBox(
              height: 96,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _AddTile(icon: Icons.photo_camera_rounded, label: 'Çek', onTap: () => _add(true)),
                  const SizedBox(width: 8),
                  _AddTile(icon: Icons.photo_library_rounded, label: 'Galeri', onTap: () => _add(false)),
                  for (var i = 0; i < _photos.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.file(_photos[i], width: 96, height: 96, fit: BoxFit.cover, cacheWidth: 300),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => setState(() => _photos.removeAt(i)),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            label('Ders'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final x in store.subjects)
                  ChoicePill(
                    label: x.name,
                    color: subjectColor(x.id),
                    selected: _subjectId == x.id,
                    onTap: () => setState(() => _subjectId = _subjectId == x.id ? null : x.id),
                  ),
              ],
            ),
            label('Konu'),
            TextField(
              controller: _topic,
              maxLength: 120,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Örn. Vitaminler', counterText: ''),
            ),
            const SizedBox(height: 18),
            AppCard(
              color: (_rights ? AppColors.green : AppColors.amber).withAlpha(p.isDark ? 40 : 20),
              border: false,
              padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
              onTap: () => setState(() => _rights = !_rights),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CheckCircle(done: _rights, size: 24, onTap: () => setState(() => _rights = !_rights)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Bu içerik bana ait ya da paylaşma iznim var. TUS kitabı, soru bankası veya kurs '
                      'materyalinden izinsiz sayfa/tablo paylaşmıyorum. İçerikte hasta adı, yüzü, dosya numarası '
                      'gibi kimliği belli eden bilgi yok. Paylaşımın tüm sorumluluğu bana aittir.',
                      style: tt.bodyMedium?.copyWith(fontSize: 13.5, height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(svc.me?.isPrivate == false ? Icons.public_rounded : Icons.lock_outline_rounded,
                    size: 16, color: p.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    svc.me?.isPrivate == false
                        ? 'Hesabın herkese açık: paylaşımı herkes görebilir'
                        : 'Hesabın gizli: sadece onayladığın takipçilerin görür',
                    style: tt.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EntryChip extends StatelessWidget {
  const _EntryChip({required this.entry, required this.file, required this.selected});
  final Entry entry;
  final File? file;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final content = file != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(file!, width: 88, height: 88, fit: BoxFit.cover, cacheWidth: 300,
                errorBuilder: (_, __, ___) => SizedBox(width: 88, height: 88, child: Icon(Icons.broken_image, color: p.muted))),
          )
        : Container(
            width: 140,
            height: 88,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: p.note, borderRadius: BorderRadius.circular(12)),
            child: Text(entry.text, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
          );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: selected ? AppColors.primary : p.border, width: selected ? 2.5 : 1),
      ),
      child: Stack(
        children: [
          content,
          Positioned(
            top: 4,
            right: 4,
            child: CheckCircle(done: selected, size: 22),
          ),
        ],
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      child: AppCard(
        padding: EdgeInsets.zero,
        radius: 16,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(height: 6),
            Text(label, style: Theme.of(context).textTheme.titleSmall),
          ],
        ),
      ),
    );
  }
}
