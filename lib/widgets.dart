import 'package:flutter/material.dart';

import 'models.dart';

const levelLabels = ['Belirsiz', 'Zayıf', 'Orta', 'İyi'];
const levelColors = <Color>[Colors.blueGrey, Colors.redAccent, Colors.orange, Colors.green];

IconData subjectIcon(String? id) => switch (id) {
      'anatomi' => Icons.accessibility_new,
      'fizyoloji' => Icons.monitor_heart_outlined,
      'biyokimya' => Icons.science_outlined,
      'mikrobiyoloji' => Icons.coronavirus_outlined,
      'patoloji' => Icons.biotech_outlined,
      'farmakoloji' => Icons.medication_outlined,
      'dahiliye' => Icons.local_hospital_outlined,
      'pediatri' => Icons.child_care,
      'cerrahi' => Icons.content_cut,
      'kadindogum' => Icons.pregnant_woman,
      'kucukstajlar' => Icons.medical_services_outlined,
      _ => Icons.menu_book_outlined,
    };

String agoText(Topic t) {
  final last = t.lastReviewed;
  if (last == null) return 'Hiç tekrar edilmedi';
  final d = daysBetween(last, DateTime.now());
  if (d == 0) return 'Bugün tekrar edildi';
  if (d == 1) return 'Dün tekrar edildi';
  return '$d gün önce tekrar edildi';
}

String fmtDur(int sec) {
  final h = sec ~/ 3600;
  final m = (sec % 3600) ~/ 60;
  if (h == 0) return '$m dk';
  if (m == 0) return '$h sa';
  return '$h sa $m dk';
}

String fmtShort(int sec) {
  if (sec < 3600) return '${sec ~/ 60}dk';
  return '${(sec / 3600).toStringAsFixed(1)}sa';
}

String fmtClock(int sec) {
  String p(int v) => v.toString().padLeft(2, '0');
  final h = sec ~/ 3600;
  final m = (sec % 3600) ~/ 60;
  final s = sec % 60;
  return h > 0 ? '${p(h)}:${p(m)}:${p(s)}' : '${p(m)}:${p(s)}';
}

double clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

/// Türkçe harfleri doğru küçülten yardımcı (İ→i, I→ı).
String trLower(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

void push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

void snack(BuildContext context, String msg, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), action: action));
}

Future<String?> askText(BuildContext context,
        {required String title, String initial = '', String hint = '', String ok = 'Kaydet'}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _TextDialog(title: title, initial: initial, hint: hint, ok: ok),
    );

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, required this.initial, required this.hint, required this.ok});
  final String title, initial, hint, ok;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _done() {
    final v = _c.text.trim();
    Navigator.pop(context, v.isEmpty ? null : v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _c,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: widget.hint),
        onSubmitted: (_) => _done(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(onPressed: _done, child: Text(widget.ok)),
      ],
    );
  }
}

Future<bool> confirmDialog(BuildContext context, String title, String message, {String ok = 'Sil'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(text,
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(color: cs.primary, fontWeight: FontWeight.w700, letterSpacing: .3)),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class EmptyHint extends StatelessWidget {
  const EmptyHint({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        children: [
          Icon(icon, size: 48, color: c),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: c)),
        ],
      ),
    );
  }
}
