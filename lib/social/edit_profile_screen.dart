import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'social_service.dart';
import 'blocked_screen.dart';
import 'social_widgets.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final SocialService _svc = context.read<SocialService>();
  late final _user = TextEditingController(text: _svc.me?.username ?? '');
  late final _name = TextEditingController(text: _svc.me?.fullName ?? '');
  late final _bio = TextEditingController(text: _svc.me?.bio ?? '');
  late final _school = TextEditingController(text: _svc.me?.school ?? '');
  late final _faculty = TextEditingController(text: _svc.me?.faculty ?? '');
  List<String> _known = [];

  @override
  void initState() {
    super.initState();
    _svc.faculties().then((v) {
      if (mounted) setState(() => _known = v);
    }).catchError((_) {});
  }
  late bool _private = _svc.me?.isPrivate ?? true;
  late bool _stats = _svc.me?.showStats ?? true;
  bool _busy = false;
  bool _avatarBusy = false;

  @override
  void dispose() {
    _user.dispose();
    _name.dispose();
    _bio.dispose();
    _school.dispose();
    _faculty.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 600, imageQuality: 85);
    if (f == null) return;
    setState(() => _avatarBusy = true);
    try {
      await _svc.uploadAvatar(await f.readAsBytes());
    } catch (e) {
      if (mounted) snack(context, socialError(e));
    }
    if (mounted) setState(() => _avatarBusy = false);
  }

  Future<void> _save() async {
    final u = _user.text.trim().toLowerCase();
    if (!RegExp(r'^[a-z0-9_.]{3,20}$').hasMatch(u)) {
      snack(context, 'Kullanıcı adı 3-20 karakter: küçük harf, rakam, _ ve .');
      return;
    }
    setState(() => _busy = true);
    try {
      await _svc.updateProfile({
        'username': u,
        'full_name': _name.text.trim(),
        'bio': _bio.text.trim(),
        'school': _school.text.trim(),
        'faculty': _faculty.text.trim().replaceAll(RegExp(r'\s+'), ' ').isEmpty
            ? null
            : _faculty.text.trim().replaceAll(RegExp(r'\s+'), ' '),
        'is_private': _private,
        'show_stats': _stats,
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) snack(context, socialError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.watch<SocialService>();
    final me = svc.me;
    final tt = Theme.of(context).textTheme;
    final p = context.pal;

    Widget label(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
          child: Text(t.toUpperCase(), style: tt.labelSmall),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profili düzenle'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              onPressed: _busy ? null : _save,
              child: const Text('Kaydet'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Center(
            child: GestureDetector(
              onTap: _avatarBusy ? null : _pickAvatar,
              child: Stack(
                children: [
                  Avatar(name: me?.displayName ?? '', url: me?.avatarUrl, size: 96),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.bg, width: 3),
                      ),
                      child: _avatarBusy
                          ? const SizedBox(
                              width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.photo_camera_rounded, size: 16, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
          label('Kullanıcı adı'),
          TextField(
            controller: _user,
            autocorrect: false,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.alternate_email_rounded)),
          ),
          label('Ad soyad'),
          TextField(controller: _name, textCapitalization: TextCapitalization.words, maxLength: 60),
          label('Fakülte (lig için)'),
          TextField(
            controller: _faculty,
            maxLength: 80,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Örn. Selçuk Üniversitesi Tıp Fakültesi'),
          ),
          Builder(builder: (context) {
            final q = trLower(_faculty.text.trim());
            final sug = _known.where((f) => q.isEmpty || trLower(f).contains(q)).where((f) => f != _faculty.text.trim()).take(6).toList();
            if (sug.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final f in sug)
                    ChoicePill(label: f, selected: false, onTap: () => setState(() => _faculty.text = f)),
                ],
              ),
            );
          }),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
            child: Text('Aynı fakülteden arkadaşlarınla aynı yazımı seç ki aynı ligde olun.', style: tt.bodySmall),
          ),
          label('Okul / dönem'),
          TextField(
            controller: _school,
            maxLength: 80,
            decoration: const InputDecoration(hintText: 'Örn. Selçuk Tıp · Dönem 6'),
          ),
          label('Hakkında'),
          TextField(
            controller: _bio,
            maxLength: 200,
            maxLines: 3,
            minLines: 2,
            decoration: const InputDecoration(hintText: 'Hedef branş, çalışma tarzın…'),
          ),
          label('Gizlilik'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const IconBadge(Icons.lock_rounded, color: AppColors.primary, size: 36),
                  title: const Text('Gizli hesap'),
                  subtitle: const Text('Paylaşımlarını sadece takip isteğini kabul ettiklerin görür'),
                  value: _private,
                  onChanged: (v) => setState(() => _private = v),
                ),
                Divider(indent: 64, color: p.border),
                SwitchListTile(
                  secondary: const IconBadge(Icons.schedule_rounded, color: AppColors.green, size: 36),
                  title: const Text('Çalışma süremi göster'),
                  subtitle: const Text('Takipçilerin ve fakülte liginde herkes haftalık süreni görür; çalışırken arkadaşların seni "şu an odakta" görür'),
                  value: _stats,
                  onChanged: (v) => setState(() => _stats = v),
                ),
              ],
            ),
          ),
          label('Hesap'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const IconBadge(Icons.block_rounded, color: AppColors.violet, size: 36),
                  title: const Text('Engellenen hesaplar'),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
                  onTap: () => push(context, const BlockedScreen()),
                ),
                Divider(indent: 64, color: p.border),
                ListTile(
                  leading: const IconBadge(Icons.logout_rounded, color: AppColors.amber, size: 36),
                  title: const Text('Çıkış yap'),
                  onTap: () async {
                    await svc.signOut();
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
                Divider(indent: 64, color: p.border),
                ListTile(
                  leading: const IconBadge(Icons.delete_forever_rounded, color: AppColors.red, size: 36),
                  title: const Text('Hesabı sil', style: TextStyle(color: AppColors.red)),
                  subtitle: const Text('Paylaşımların, takiplerin ve yorumların kalıcı olarak silinir'),
                  onTap: () async {
                    final ok = await confirmDialog(
                      context,
                      'Hesap kalıcı olarak silinsin mi?',
                      'Sunucudaki tüm paylaşım, fotoğraf, beğeni ve yorumların silinir. Telefonundaki defter etkilenmez. Bu işlem geri alınamaz.',
                      ok: 'Hesabı sil',
                    );
                    if (!ok) return;
                    try {
                      await svc.deleteAccount();
                      if (context.mounted) Navigator.pop(context);
                    } catch (e) {
                      if (context.mounted) snack(context, socialError(e));
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
