import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

const levelLabels = ['Belirsiz', 'Zayıf', 'Orta', 'İyi'];
const levelColors = <Color>[Color(0xFFB4B4C0), AppColors.red, AppColors.amber, AppColors.green];

/// Derslerin uyumlu, modern renk paleti (kayıtlı renkten bağımsız).
Color subjectColor(String? id) => switch (id) {
      'anatomi' => const Color(0xFFF0506E),
      'histoloji' => const Color(0xFFF59E0B),
      'fizyoloji' => const Color(0xFFFF8A4C),
      'biyokimya' => const Color(0xFFF2A900),
      'mikrobiyoloji' => const Color(0xFF12B886),
      'patoloji' => const Color(0xFF0EA5A4),
      'farmakoloji' => const Color(0xFF3B82F6),
      'dahiliye' => const Color(0xFF7C5CFF),
      'pediatri' => const Color(0xFFEC4899),
      'cerrahi' => const Color(0xFF06B6D4),
      'kadindogum' => const Color(0xFFB45CE8),
      'kucukstajlar' => const Color(0xFF64748B),
      _ => const Color(0xFF8E8E9C),
    };

IconData subjectIcon(String? id) => switch (id) {
      'anatomi' => Icons.accessibility_new_rounded,
      'histoloji' => Icons.grain_rounded,
      'fizyoloji' => Icons.monitor_heart_rounded,
      'biyokimya' => Icons.science_rounded,
      'mikrobiyoloji' => Icons.coronavirus_rounded,
      'patoloji' => Icons.biotech_rounded,
      'farmakoloji' => Icons.medication_rounded,
      'dahiliye' => Icons.local_hospital_rounded,
      'pediatri' => Icons.child_care_rounded,
      'cerrahi' => Icons.content_cut_rounded,
      'kadindogum' => Icons.pregnant_woman_rounded,
      'kucukstajlar' => Icons.medical_services_rounded,
      _ => Icons.menu_book_rounded,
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
  if (sec < 3600) return '${sec ~/ 60} dk';
  final h = sec / 3600;
  return h >= 10 ? '${h.round()} sa' : '${h.toStringAsFixed(1).replaceAll('.', ',')} sa';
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

