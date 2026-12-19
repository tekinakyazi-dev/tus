import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';

/// Not ya da fotoğrafı olan ve 30 günden uzun süredir (ya da hiç) yedeklenmemiş defter.
bool backupOverdue(AppStore s) {
  final entries = s.allTopics.fold<int>(0, (a, t) => a + t.entries.length);
  if (entries < 10) return false;
  final last = s.settings.lastBackup;
  if (last == null) return true;
  final d = DateTime.tryParse(last);
  return d == null || daysBetween(d, DateTime.now()) >= 30;
}

String lastBackupText(AppStore s) {
  final last = s.settings.lastBackup == null ? null : DateTime.tryParse(s.settings.lastBackup!);
  if (last == null) return 'Henüz yedek alınmadı';
  final d = daysBetween(last, DateTime.now());
  return d == 0
      ? 'Son yedek bugün alındı'
      : d == 1
          ? 'Son yedek dün alındı'
          : 'Son yedek $d gün önce alındı';
}

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  String? _busy; // gösterilen iş ("Yedek hazırlanıyor…")

  Future<void> _export() async {
    final s = context.read<AppStore>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = 'Yedek hazırlanıyor…');
    String path;
    int photos;
    try {
      (path, photos) = await s.exportBackup();
    } catch (e) {
      debugPrint('Yedek oluşturulamadı: $e');
      if (mounted) setState(() => _busy = null);
      messenger.showSnackBar(const SnackBar(content: Text('Yedek oluşturulamadı. Telefonda yer olduğundan emin ol.')));
      return;
    }
    if (!mounted) return;
    setState(() => _busy = null);
    final file = File(path);
    final size = await file.length();
    if (!mounted) return;
    final name = path.split('/').last;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text('Yedek hazır: $photos fotoğraf, ${_mb(size)}',
                    style: Theme.of(c).textTheme.titleMedium),
              ),
              if (FilePicker.supportsSaveFileFromStream)
                ListTile(
                  leading: const Icon(Icons.save_alt_rounded),
                  title: const Text('Telefona kaydet'),
                  subtitle: const Text('İndirilenler ya da seçtiğin bir klasör'),
                  onTap: () => Navigator.pop(c, 'save'),
                ),
              ListTile(
                leading: const Icon(Icons.ios_share_rounded),
                title: const Text('Paylaş'),
                subtitle: const Text('Google Drive, e-posta ya da başka bir uygulamaya gönder'),
                onTap: () => Navigator.pop(c, 'share'),
              ),
            ],
          ),
        ),
      ),
    );
    var done = false;
    try {
      if (choice == 'save') {
        final uri = await FilePicker.saveFileFromStream(
          fileName: name,
          data: file.openRead().map((c) => c is Uint8List ? c : Uint8List.fromList(c)),
          mimeType: 'application/zip',
          dialogTitle: 'Yedeği kaydet',
        );
        done = uri != null;
      } else if (choice == 'share') {
        final r = await SharePlus.instance.share(ShareParams(
          files: [XFile(path, mimeType: 'application/zip')],
          subject: 'TUS Defterim yedeği',
        ));
        done = r.status != ShareResultStatus.dismissed;
      }
    } catch (e) {
      debugPrint('Yedek kaydedilemedi: $e');
      messenger.showSnackBar(const SnackBar(content: Text('Yedek kaydedilemedi.')));
    }
    if (done) {
      s.updateSettings((x) => x.lastBackup = DateTime.now().toIso8601String(), reschedule: false);
      messenger.showSnackBar(const SnackBar(content: Text('Yedek alındı. Dosyayı telefon dışında da saklamayı unutma.')));
    }
  }

  Future<void> _import() async {
    final s = context.read<AppStore>();
    final messenger = ScaffoldMessenger.of(context);
    PlatformFile? picked;
    try {
      picked = await FilePicker.pickFile(dialogTitle: 'Yedek dosyasını seç');
    } catch (e) {
      debugPrint('Dosya seçilemedi: $e');
    }
    if (picked == null || !mounted) return;
    final ok = await confirmDialog(
      context,
      'Yedek geri yüklensin mi?',
      'Bu telefondaki notlar, plan, süreler ve kartlar yedektekilerle değiştirilecek. '
          'Şu anki verinin bir kopyası telefonda saklanır.',
      ok: 'Geri yükle',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = 'Yedek geri yükleniyor…');
    File? tmp;
    try {
      final dir = await getTemporaryDirectory();
      tmp = File('${dir.path}/geri_yukle_${DateTime.now().millisecondsSinceEpoch}.zip');
      final sink = tmp.openWrite();
      await sink.addStream(picked.xFile.openRead());
      await sink.close();
      final n = await s.importBackup(tmp.path);
      messenger.showSnackBar(SnackBar(content: Text('Yedek geri yüklendi: $n not ve fotoğraf.')));
    } on FormatException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message.isEmpty ? 'Bu dosya okunamadı.' : e.message)));
    } catch (e) {
      debugPrint('Geri yüklenemedi: $e');
      messenger.showSnackBar(const SnackBar(
          content: Text('Bu dosya bir TUS Defterim yedeği değil ya da bozuk. Verine dokunulmadı.')));
    } finally {
      try {
        if (tmp != null && await tmp.exists()) await tmp.delete();
      } catch (_) {}
      if (mounted) setState(() => _busy = null);
    }
  }

  static String _mb(int bytes) {
    final mb = bytes / (1024 * 1024);
    return mb < 1 ? '${(bytes / 1024).ceil()} KB' : '${mb.toStringAsFixed(1).replaceAll('.', ',')} MB';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tt = Theme.of(context).textTheme;
    final entries = s.allTopics.fold<int>(0, (a, t) => a + t.entries.length);
    return PopScope(
      canPop: _busy == null,
      child: Scaffold(
        appBar: AppBar(),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
          children: [
            const PageHeader(subtitle: 'Notların kaybolmasın', title: 'Yedekle ve geri yükle'),
            AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    IconBadge(Icons.cloud_done_rounded,
                        color: backupOverdue(s) ? AppColors.orange : AppColors.green, size: 44),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(lastBackupText(s), style: tt.titleMedium),
                          const SizedBox(height: 2),
                          Text('$entries not ve fotoğraf · ${s.sessions.length} çalışma kaydı', style: tt.bodySmall),
                        ],
                      ),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  Text(
                    'Notların ve fotoğrafların sadece bu telefonda duruyor. Telefonu değiştirirsen ya da '
                    'uygulamayı silersen hepsi gider. Ara ara yedek alıp dosyayı Drive\'a ya da bilgisayarına koy.',
                    style: tt.bodySmall?.copyWith(height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_busy != null)
              AppCard(
                padding: const EdgeInsets.all(18),
                child: Row(children: [
                  const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                  const SizedBox(width: 14),
                  Expanded(child: Text(_busy!, style: tt.titleSmall)),
                ]),
              )
            else ...[
              FilledButton.icon(
                onPressed: _export,
                icon: const Icon(Icons.backup_rounded),
                label: const Text('Yedek al'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54)),
                onPressed: _import,
                icon: const Icon(Icons.settings_backup_restore_rounded),
                label: const Text('Yedekten geri yükle'),
              ),
            ],
            const SizedBox(height: 16),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const IconBadge(Icons.cloud_sync_rounded, color: AppColors.primary, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Otomatik Google yedeği', style: tt.titleSmall),
                        const SizedBox(height: 4),
                        Text(
                          'Telefonun Ayarlar › Google › Yedekleme bölümü açıksa notların, planın ve kayıtların '
                          'Android tarafından kendiliğinden Google hesabına yedeklenir; telefon değişince geri gelir. '
                          'Fotoğraflar bu yedeğe sığmadığı için girmez, telefondan telefona kabloyla ya da kablosuz '
                          'aktarımda ise taşınır. Fotoğraflar için ara ara buradan elle yedek al.',
                          style: tt.bodySmall?.copyWith(height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Yedek; notları, fotoğrafları, planı, çalışma sürelerini, soru kayıtlarını, kartları ve ayarları içerir. '
              'Hesabın ve paylaşımların zaten sunucuda durduğu için yedeğe girmez.',
              style: tt.bodySmall?.copyWith(height: 1.5),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
