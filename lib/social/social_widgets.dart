import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'auth_screen.dart';
import 'post_detail_screen.dart';
import 'profile_screen.dart';
import 'social_models.dart';
import 'social_service.dart';

/// Yuvarlak profil fotoğrafı; yoksa baş harfli renkli daire.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.url, this.size = 40});
  final String name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letter = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: AppColors.heroGradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Text(letter, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.42)),
    );
    if (url == null || url!.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        url!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

/// Gizli depodaki bir fotoğrafı geçici bağlantıyla gösterir.
class SignedImage extends StatefulWidget {
  const SignedImage(this.path, {super.key, this.fit = BoxFit.cover});
  final String path;
  final BoxFit fit;

  @override
  State<SignedImage> createState() => _SignedImageState();
}

class _SignedImageState extends State<SignedImage> {
  late Future<String?> _url = context.read<SocialService>().imageUrl(widget.path);

  @override
  void didUpdateWidget(SignedImage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _url = context.read<SocialService>().imageUrl(widget.path);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    // Yerel dosya yolu (önizleme/demo) doğrudan gösterilir; sunucu yolları "kullanici/…" biçimindedir.
    if (widget.path.startsWith('/')) {
      return Image.file(File(widget.path), fit: widget.fit);
    }
    return FutureBuilder<String?>(
      future: _url,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Container(color: p.surface2);
        }
        final url = snap.data;
        if (url == null) {
          return Container(color: p.surface2, child: Icon(Icons.broken_image_outlined, color: p.muted));
        }
        return Image.network(
          url,
          fit: widget.fit,
          loadingBuilder: (_, child, prog) => prog == null ? child : Container(color: p.surface2),
          errorBuilder: (_, __, ___) =>
              Container(color: p.surface2, child: Icon(Icons.broken_image_outlined, color: p.muted)),
        );
      },
    );
  }
}

/// Giriş yapılmamışsa gösterilen kart.
class SignInPrompt extends StatelessWidget {
  const SignInPrompt({super.key, required this.title, required this.text});
  final String title, text;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
      child: Column(
        children: [
          const IconBadge(Icons.groups_rounded, color: AppColors.primary, size: 64),
          const SizedBox(height: 16),
          Text(title, style: tt.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(text, style: tt.bodySmall?.copyWith(height: 1.5), textAlign: TextAlign.center),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => push(context, const AuthScreen(startWithSignUp: true)),
              child: const Text('Hesap oluştur'),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => push(context, const AuthScreen()),
            child: const Text('Zaten hesabım var, giriş yap'),
          ),
        ],
      ),
    );
  }
}

/// Akıştaki tek bir paylaşım.
class PostCard extends StatefulWidget {
  const PostCard({super.key, required this.post, this.onDeleted, this.openable = true});
  final Post post;
  final VoidCallback? onDeleted;
  final bool openable;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  int _page = 0;
  bool _expanded = false;
  bool _heart = false;

  Post get p => widget.post;

  Future<void> _like({bool onlyAdd = false}) async {
    if (onlyAdd && p.liked) return;
    HapticFeedback.lightImpact();
    final svc = context.read<SocialService>();
    setState(() {});
    try {
      final f = svc.toggleLike(p);
      setState(() {});
      await f;
    } catch (e) {
      if (mounted) snack(context, socialError(e));
    }
    if (mounted) setState(() {});
  }

  Future<void> _doubleTap() async {
    setState(() => _heart = true);
    _like(onlyAdd: true);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (mounted) setState(() => _heart = false);
  }

  Future<void> _saveToNotebook() async {
    final svc = context.read<SocialService>();
    final store = context.read<AppStore>();
    final messenger = ScaffoldMessenger.of(context);
    final subjectId = p.subjectId ?? 'kucukstajlar';
    final t = store.findOrCreateTopic(
      store.subject(subjectId) == null ? 'kucukstajlar' : subjectId,
      p.topicTitle.isEmpty ? 'Kaydedilenler' : p.topicTitle,
    );
    messenger.showSnackBar(const SnackBar(content: Text('Defterine ekleniyor…')));
    try {
      final credit = '@${p.username} paylaşımından';
      if (p.body.isNotEmpty) store.addText(t, '${p.body}\n\n— $credit');
      for (final path in p.images) {
        final bytes = await svc.downloadImage(path);
        await store.addPhotoBytes(t, bytes,
            ext: path.endsWith('.png') ? '.png' : '.jpg', caption: p.body.isEmpty ? credit : '');
      }
      svc.recordSave(p.id);
      p.saveCount++;
      if (mounted) setState(() {});
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('"${t.title}" konusuna eklendi')));
    } catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(socialError(e))));
    }
  }

  void _menu() {
    final svc = context.read<SocialService>();
    final mine = p.userId == svc.uid;
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.bookmark_add_outlined),
              title: const Text('Defterime ekle'),
              subtitle: const Text('Kendi konuna kopyalanır, internetsiz de görürsün'),
              onTap: () {
                Navigator.pop(c);
                _saveToNotebook();
              },
            ),
            if (!mine)
              ListTile(
                leading: const Icon(Icons.person_outline_rounded),
                title: Text('@${p.username} profiline git'),
                onTap: () {
                  Navigator.pop(c);
                  push(context, UserProfileScreen(userId: p.userId));
                },
              ),
            if (!mine)
              ListTile(
                leading: const Icon(Icons.block_rounded, color: AppColors.red),
                title: Text('@${p.username} kullanıcısını engelle', style: const TextStyle(color: AppColors.red)),
                onTap: () async {
                  Navigator.pop(c);
                  final ok = await confirmDialog(context, '@${p.username} engellensin mi?',
                      'Karşılıklı takipler silinir; birbirinizin paylaşım ve yorumlarını görmezsiniz.',
                      ok: 'Engelle');
                  if (!ok) return;
                  try {
                    await svc.block(p.userId);
                    widget.onDeleted?.call();
                    if (mounted) snack(context, '@${p.username} engellendi');
                  } catch (e) {
                    if (mounted) snack(context, socialError(e));
                  }
                },
              ),
            if (!mine)
              ListTile(
                leading: const Icon(Icons.flag_outlined, color: AppColors.red),
                title: const Text('Bildir', style: TextStyle(color: AppColors.red)),
                subtitle: const Text('Telif ihlali, uygunsuz içerik ya da spam'),
                onTap: () {
                  Navigator.pop(c);
                  _report();
                },
              ),
            if (mine)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
                title: const Text('Paylaşımı sil', style: TextStyle(color: AppColors.red)),
                onTap: () async {
                  Navigator.pop(c);
                  final ok = await confirmDialog(context, 'Paylaşım silinsin mi?', 'Beğeniler ve yorumlar da silinir.');
                  if (!ok) return;
                  try {
                    await svc.deletePost(p);
                    widget.onDeleted?.call();
                  } catch (e) {
                    if (mounted) snack(context, socialError(e));
                  }
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _report() async {
    final svc = context.read<SocialService>();
    const reasons = [
      ('copyright', 'Telif hakkı ihlali', 'Kitap, soru bankası veya kurs materyali izinsiz paylaşılmış'),
      ('inappropriate', 'Uygunsuz içerik', 'Hakaret, hasta mahremiyeti ihlali vb.'),
      ('spam', 'Spam / reklam', null),
      ('other', 'Diğer', null),
    ];
    final reason = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Neden bildiriyorsun?', style: Theme.of(c).textTheme.titleLarge),
            ),
            for (final (k, title, sub) in reasons)
              ListTile(
                title: Text(title),
                subtitle: sub == null ? null : Text(sub),
                onTap: () => Navigator.pop(c, k),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (reason == null) return;
    try {
      await svc.report(p.id, reason);
      if (mounted) snack(context, 'Bildirimin alındı. Birden fazla bildirim alan paylaşımlar gizlenir.');
    } catch (e) {
      if (mounted) snack(context, socialError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final tt = Theme.of(context).textTheme;
    final color = p.subjectId == null ? AppColors.primary : subjectColor(p.subjectId);
    final long = p.body.length > 220 || '\n'.allMatches(p.body).length > 5;

    return AppCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: EdgeInsets.zero,
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Üst bilgi
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 4, 10),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => push(context, UserProfileScreen(userId: p.userId)),
                  child: Avatar(name: p.displayName, url: p.avatarUrl, size: 40),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => push(context, UserProfileScreen(userId: p.userId)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.username, style: tt.titleSmall),
                        Text(timeAgo(p.createdAt), style: tt.bodySmall),
                      ],
                    ),
                  ),
                ),
                IconButton(onPressed: _menu, icon: Icon(Icons.more_horiz_rounded, color: pal.muted)),
              ],
            ),
          ),
          if (p.hidden)
            Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.red.withAlpha(24), borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  const Icon(Icons.visibility_off_rounded, size: 18, color: AppColors.red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Bu paylaşım bildirimler nedeniyle gizlendi; sadece sen görüyorsun.',
                        style: tt.bodySmall?.copyWith(color: AppColors.red)),
                  ),
                ],
              ),
            ),
          // Ders / konu
          if (p.subjectId != null || p.topicTitle.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (p.subjectId != null)
                    PillTag(
                      p.subjectId == null ? '' : (context.read<AppStore>().subject(p.subjectId)?.name ?? ''),
                      color: color,
                      icon: subjectIcon(p.subjectId),
                    ),
                  if (p.topicTitle.isNotEmpty) PillTag(p.topicTitle, color: pal.muted),
                ],
              ),
            ),
          // Fotoğraflar
          if (p.images.isNotEmpty)
            GestureDetector(
              onDoubleTap: _doubleTap,
              onTap: () => push(context, NetworkPhotoViewer(paths: p.images, initial: _page)),
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PageView.builder(
                      itemCount: p.images.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (_, i) => SignedImage(p.images[i]),
                    ),
                    if (p.images.length > 1)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(99)),
                          child: Text('${_page + 1}/${p.images.length}',
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    IgnorePointer(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: _heart ? 1 : 0,
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutBack,
                          scale: _heart ? 1 : 0.4,
                          child: const Center(
                            child: Icon(Icons.favorite_rounded, color: Colors.white, size: 110, shadows: [
                              Shadow(color: Colors.black38, blurRadius: 24),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          // Yazı
          if (p.body.isNotEmpty)
            GestureDetector(
              onDoubleTap: p.images.isEmpty ? _doubleTap : null,
              onTap: long ? () => setState(() => _expanded = !_expanded) : null,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.body,
                      style: tt.bodyMedium?.copyWith(height: 1.55),
                      maxLines: _expanded || !long ? null : 6,
                      overflow: _expanded || !long ? null : TextOverflow.fade,
                    ),
                    if (long && !_expanded)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('devamını gör', style: tt.labelMedium),
                      ),
                  ],
                ),
              ),
            ),
          // Eylemler
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
            child: Row(
              children: [
                _ActionBtn(
                  icon: p.liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: p.liked ? AppColors.red : pal.text,
                  label: p.likeCount > 0 ? '${p.likeCount}' : null,
                  onTap: _like,
                ),
                _ActionBtn(
                  icon: Icons.mode_comment_outlined,
                  color: pal.text,
                  label: p.commentCount > 0 ? '${p.commentCount}' : null,
                  onTap: widget.openable
                      ? () async {
                          await push2(context, PostDetailScreen(post: p));
                          if (mounted) setState(() {});
                        }
                      : null,
                ),
                const Spacer(),
                _ActionBtn(
                  icon: Icons.bookmark_add_outlined,
                  color: pal.text,
                  label: p.saveCount > 0 ? 'Defterime · ${p.saveCount}' : 'Defterime',
                  onTap: _saveToNotebook,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> push2(BuildContext context, Widget page) =>
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({required this.icon, required this.color, this.label, this.onTap});
  final IconData icon;
  final Color color;
  final String? label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(icon, key: ValueKey(icon), color: color, size: 24),
            ),
            if (label != null) ...[
              const SizedBox(width: 6),
              Text(label!, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: color)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Paylaşım fotoğraflarını tam ekran, yakınlaştırılabilir gösterir.
class NetworkPhotoViewer extends StatefulWidget {
  const NetworkPhotoViewer({super.key, required this.paths, this.initial = 0});
  final List<String> paths;
  final int initial;

  @override
  State<NetworkPhotoViewer> createState() => _NetworkPhotoViewerState();
}

class _NetworkPhotoViewerState extends State<NetworkPhotoViewer> {
  late final _pc = PageController(initialPage: widget.initial);
  late int _i = widget.initial;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_i + 1} / ${widget.paths.length}', style: const TextStyle(color: Colors.white)),
      ),
      body: PageView.builder(
        controller: _pc,
        itemCount: widget.paths.length,
        onPageChanged: (i) => setState(() => _i = i),
        itemBuilder: (_, i) => InteractiveViewer(
          minScale: 1,
          maxScale: 6,
          child: Center(child: SignedImage(widget.paths[i], fit: BoxFit.contain)),
        ),
      ),
    );
  }
}

/// Kullanıcı satırı (arama, takipçi listesi, istekler).
class UserTile extends StatelessWidget {
  const UserTile({super.key, required this.profile, this.trailing, this.onTap});
  final Profile profile;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap ?? () => push(context, UserProfileScreen(userId: profile.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Avatar(name: profile.displayName, url: profile.avatarUrl, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: Text(profile.username, style: tt.titleSmall, overflow: TextOverflow.ellipsis)),
                      if (profile.isPrivate) ...[
                        const SizedBox(width: 4),
                        Icon(Icons.lock_rounded, size: 13, color: context.pal.muted),
                      ],
                    ],
                  ),
                  Text(
                    [if (profile.fullName.isNotEmpty) profile.fullName, if (profile.school.isNotEmpty) profile.school]
                        .join(' · '),
                    style: tt.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}
