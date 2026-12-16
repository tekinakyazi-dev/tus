import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'social_service.dart';

/// Mağaza bağlantısı yayınlanınca buraya yazılır; boşsa paylaşım metninde bağlantı olmaz.
const kAppLink = '';

String inviteText(String? username) {
  final code = username == null ? '' : ' Kayıt olurken davet kodum: $username — birbirimizi otomatik takip ederiz.';
  final link = kAppLink.isEmpty ? '' : '\n$kAppLink';
  return 'TUS Defterim ile çalışıyorum: notlarım, tablolarım ve tekrarlarım tek yerde.$code$link';
}

Future<void> shareInvite(BuildContext context) async {
  final me = context.read<SocialService>().me;
  await SharePlus.instance.share(ShareParams(text: inviteText(me?.username), subject: 'TUS Defterim daveti'));
}

/// Instagram hikâyesi boyutunda (9:16) paylaşım görseli.
class ShareCardScreen extends StatefulWidget {
  const ShareCardScreen({super.key, this.rankText});
  final String? rankText;

  @override
  State<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends State<ShareCardScreen> {
  final _key = GlobalKey();
  int _style = 0;
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final username = context.read<SocialService>().me?.username;
    try {
      final boundary = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/tus_defterim_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(data!.buffer.asUint8List(), flush: true);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: inviteText(username),
      ));
    } catch (e) {
      messenger.showSnackBar(const SnackBar(content: Text('Görsel hazırlanamadı')));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Haftamı paylaş')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: FittedBox(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [BoxShadow(color: Colors.black.withAlpha(40), blurRadius: 30, offset: const Offset(0, 12))],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: RepaintBoundary(
                          key: _key,
                          child: StoryCard(style: _style, rankText: widget.rankText),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              PillToggle<int>(
                options: const [(0, 'Mor', null), (1, 'Gece', null), (2, 'Açık', null)],
                value: _style,
                onChanged: (v) => setState(() => _style = v),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _share,
                  icon: _busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.ios_share_rounded),
                  label: const Text('Hikâyende paylaş'),
                ),
              ),
              const SizedBox(height: 6),
              Text('Instagram, WhatsApp ya da istediğin uygulamaya gönder. Davet kodun da eklenir.',
                  style: tt.bodySmall, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

/// 360×640 mantıksal boyutta kart (3x ile 1080×1920 PNG).
class StoryCard extends StatelessWidget {
  const StoryCard({super.key, this.style = 0, this.rankText});
  final int style;
  final String? rankText;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final me = context.watch<SocialService>().me;
    final now = DateTime.now();
    final days = List.generate(7, (i) => DateTime(now.year, now.month, now.day - 6 + i));
    final vals = days.map(s.secondsOn).toList();
    final week = vals.fold<int>(0, (a, b) => a + b);
    final maxV = vals.fold<int>(1, (a, b) => a > b ? a : b);
    final since = DateTime(now.year, now.month, now.day - 6);
    final reviews = s.allTopics.fold<int>(0, (a, t) => a + t.reviews.where((r) => !r.isBefore(since)).length);
    final bySub = <String, int>{};
    for (final x in s.sessions) {
      if (!x.start.isBefore(since) && x.subjectId != null) bySub[x.subjectId!] = (bySub[x.subjectId!] ?? 0) + x.seconds;
    }
    final top = bySub.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final topMax = top.isEmpty ? 1 : top.first.value;
    final exam = s.daysToExam;

    final light = style == 2;
    final fg = light ? const Color(0xFF15122B) : Colors.white;
    final sub = light ? const Color(0xFF5C5873) : Colors.white.withAlpha(200);
    final chip = light ? const Color(0xFFFFFFFF) : Colors.white.withAlpha(34);
    final bg = switch (style) {
      1 => const LinearGradient(colors: [Color(0xFF1B1640), Color(0xFF0B0A18)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      2 => const LinearGradient(colors: [Color(0xFFF4F1FF), Color(0xFFE3DCFF)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      _ => const LinearGradient(colors: [Color(0xFF7A6CFF), Color(0xFF4326DB)], begin: Alignment.topLeft, end: Alignment.bottomRight),
    };

    Widget stat(IconData icon, String value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: chip, borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                Icon(icon, size: 18, color: light ? AppColors.primary : Colors.white),
                const SizedBox(height: 4),
                Text(value, style: TextStyle(color: fg, fontSize: 20, fontWeight: FontWeight.w800)),
                Text(label, style: TextStyle(color: sub, fontSize: 10.5, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        );

    return Container(
      width: 360,
      height: 640,
      padding: const EdgeInsets.fromLTRB(26, 34, 26, 26),
      decoration: BoxDecoration(gradient: bg),
      child: DefaultTextStyle(
        style: TextStyle(fontFamily: 'Jakarta', color: fg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset('assets/icon/icon.png', width: 34, height: 34),
                ),
                const SizedBox(width: 10),
                Text('TUS Defterim', style: TextStyle(color: fg, fontSize: 17, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 34),
            Text('Bu hafta çalıştım', style: TextStyle(color: sub, fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(fmtDur(week),
                style: TextStyle(color: fg, fontSize: 50, fontWeight: FontWeight.w800, letterSpacing: -2, height: 1.05)),
            if (rankText != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(color: AppColors.amber, borderRadius: BorderRadius.circular(99)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.emoji_events_rounded, size: 16, color: Color(0xFF3A2600)),
                  const SizedBox(width: 6),
                  Text(rankText!, style: const TextStyle(color: Color(0xFF3A2600), fontSize: 13, fontWeight: FontWeight.w800)),
                ]),
              ),
            ],
            const SizedBox(height: 22),
            Row(children: [
              stat(Icons.local_fire_department_rounded, '${s.streak}', 'gün seri'),
              const SizedBox(width: 8),
              stat(Icons.flag_rounded, exam == null ? '—' : '$exam', "TUS'a gün"),
              const SizedBox(width: 8),
              stat(Icons.replay_rounded, '$reviews', 'tekrar'),
            ]),
            const SizedBox(height: 22),
            SizedBox(
              height: 92,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            height: 4 + 64 * vals[i] / maxV,
                            margin: const EdgeInsets.symmetric(horizontal: 5),
                            decoration: BoxDecoration(
                              color: i == 6 ? (light ? AppColors.primary : Colors.white) : (light ? AppColors.primary.withAlpha(90) : Colors.white.withAlpha(110)),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(_dayLetter(days[i]), style: TextStyle(color: sub, fontSize: 10.5, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            for (final e in top.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(
                  children: [
                    SizedBox(
                      width: 104,
                      child: Text(s.subject(e.key)?.name ?? '',
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: fg, fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                    Expanded(
                      child: SoftBar(
                        value: e.value / topMax,
                        color: subjectColor(e.key),
                        height: 8,
                        track: light ? Colors.white : Colors.white.withAlpha(40),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(fmtShort(e.value), style: TextStyle(color: sub, fontSize: 11, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            const Spacer(),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: chip, borderRadius: BorderRadius.circular(18)),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(me == null ? 'Sen de katıl' : '@${me.username}',
                            style: TextStyle(color: fg, fontSize: 15, fontWeight: FontWeight.w800)),
                        Text(me == null ? 'TUS Defterim' : 'Davet kodum: ${me.username}',
                            style: TextStyle(color: sub, fontSize: 11.5, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  Icon(Icons.person_add_alt_1_rounded, color: fg.withAlpha(170), size: 28),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _dayLetter(DateTime d) => const ['Pt', 'Sa', 'Ça', 'Pe', 'Cu', 'Ct', 'Pz'][d.weekday - 1];
}

/// Birkaç ekranın kullandığı küçük yardımcı: kartı ana menüden aç.
void openShareCard(BuildContext context, {String? rankText}) =>
    push(context, ShareCardScreen(rankText: rankText));
