import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';

/// Soru çözümü ve deneme sınavı takibi. Deneme neti TUS'taki gibi
/// "4 yanlış 1 doğruyu götürür" kuralıyla hesaplanır.
class QuestionsScreen extends StatelessWidget {
  const QuestionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final p = context.pal;
    final tt = Theme.of(context).textTheme;
    final now = DateTime.now();
    final since30 = dateOnly(now).subtract(const Duration(days: 29));
    final since7 = dateOnly(now).subtract(const Duration(days: 6));

    final logs = [...s.quizLogs]..sort((a, b) => b.date.compareTo(a.date));
    final recent = logs.where((q) => !q.date.isBefore(since30)).toList();
    final week = logs.where((q) => !q.date.isBefore(since7)).fold<int>(0, (a, q) => a + q.total);
    final c30 = recent.fold<int>(0, (a, q) => a + q.correct);
    final w30 = recent.fold<int>(0, (a, q) => a + q.wrong);
    final acc30 = c30 + w30 == 0 ? null : c30 / (c30 + w30);
    final exams = logs.where((q) => q.isExam).toList();
    final practice = logs.where((q) => !q.isExam).toList();

    // Derslere göre son 30 gün
    final bySub = <String?, (int, int, int)>{};
    for (final q in recent.where((q) => !q.isExam)) {
      final v = bySub[q.subjectId] ?? (0, 0, 0);
      bySub[q.subjectId] = (v.$1 + q.total, v.$2 + q.correct, v.$3 + q.wrong);
    }
    final subRows = bySub.entries.toList()..sort((a, b) => b.value.$1.compareTo(a.value.$1));

    return Scaffold(
      appBar: AppBar(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showQuizEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Kayıt ekle'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
        children: [
          const PageHeader(subtitle: 'Soru çözümü ve denemeler', title: 'Soru takibi'),
          Row(
            children: [
              Expanded(child: _Tile('${s.questionsOn(now)}', 'bugün', AppColors.primary)),
              const SizedBox(width: 10),
              Expanded(child: _Tile('$week', 'son 7 gün', AppColors.violet)),
              const SizedBox(width: 10),
              Expanded(
                child: _Tile(acc30 == null ? '—' : '%${(acc30 * 100).round()}', 'doğru oranı', AppColors.green),
              ),
            ],
          ),
          if (logs.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: EmptyState(
                icon: Icons.quiz_outlined,
                title: 'Henüz kayıt yok',
                text: 'Çözdüğün soru setlerini ve denemelerini ekle; derslere göre doğru oranını ve deneme netlerini burada gör.',
              ),
            ),
          if (subRows.isNotEmpty) ...[
            const SectionTitle('Derslere göre · son 30 gün'),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < subRows.length; i++) ...[
                    if (i > 0) Divider(indent: 64, color: p.border),
                    _SubjectAccuracy(
                      subjectId: subRows[i].key,
                      name: s.subject(subRows[i].key)?.name ?? 'Karışık',
                      total: subRows[i].value.$1,
                      correct: subRows[i].value.$2,
                      wrong: subRows[i].value.$3,
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (exams.isNotEmpty) ...[
            SectionTitle('Denemeler', trailingText: '${exams.length}'),
            _ExamTrend(exams: exams.take(10).toList().reversed.toList()),
            for (final q in exams) _LogTile(log: q),
          ],
          if (practice.isNotEmpty) ...[
            SectionTitle('Soru setleri', trailingText: '${practice.length}'),
            for (final q in practice.take(60)) _LogTile(log: q),
          ],
          if (logs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('Silmek için kaydı sola kaydır. Net = doğru − yanlış ÷ 4.',
                  style: tt.bodySmall, textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.value, this.label, this.color);
  final String value, label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      child: Column(
        children: [
          Text(value, style: tt.headlineSmall?.copyWith(color: color)),
          const SizedBox(height: 2),
          Text(label, style: tt.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _SubjectAccuracy extends StatelessWidget {
  const _SubjectAccuracy({
    required this.subjectId,
    required this.name,
    required this.total,
    required this.correct,
    required this.wrong,
  });
  final String? subjectId;
  final String name;
  final int total, correct, wrong;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final color = subjectId == null ? AppColors.primary : subjectColor(subjectId);
    final acc = correct + wrong == 0 ? 0.0 : correct / (correct + wrong);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
      child: Row(
        children: [
          IconBadge(subjectIcon(subjectId), color: color, size: 36),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(name, style: tt.titleSmall)),
                    Text('$total soru · %${(acc * 100).round()}', style: tt.labelMedium),
                  ],
                ),
                const SizedBox(height: 7),
                SoftBar(value: acc, color: acc < 0.5 ? AppColors.red : (acc < 0.7 ? AppColors.amber : AppColors.green)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Son denemelerin netleri, eskiden yeniye küçük çubuklar.
class _ExamTrend extends StatelessWidget {
  const _ExamTrend({required this.exams});
  final List<QuizLog> exams;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (exams.length < 2) return const SizedBox.shrink();
    final maxNet = exams.map((e) => e.net).fold<double>(1, (a, b) => b > a ? b : a);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: SizedBox(
        height: 120,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final e in exams)
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(fmtNet(e.net), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: p.muted)),
                    const SizedBox(height: 4),
                    Container(
                      height: 4 + 76 * (e.net < 0 ? 0 : e.net / maxNet),
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        gradient: const LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [AppColors.primary, AppColors.violet],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(DateFormat('d/M').format(e.date), style: TextStyle(fontSize: 10.5, color: p.muted)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.log});
  final QuizLog log;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final tt = Theme.of(context).textTheme;
    final q = log;
    final title = q.isExam
        ? (q.label.isEmpty ? 'Deneme' : q.label)
        : [s.subject(q.subjectId)?.name ?? 'Karışık', if (q.label.isNotEmpty) q.label].join(' · ');
    final detail = '${DateFormat('d MMM').format(q.date)} · ${q.correct} D  ${q.wrong} Y  ${q.blank} B';
    return Dismissible(
      key: ValueKey(q.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(22)),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) {
        s.deleteQuiz(q);
        snack(context, 'Kayıt silindi', action: SnackBarAction(label: 'Geri al', onPressed: () => s.restoreQuiz(q)));
      },
      child: AppCard(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
        child: Row(
          children: [
            IconBadge(
              q.isExam ? Icons.assignment_rounded : subjectIcon(q.subjectId),
              color: q.isExam || q.subjectId == null ? AppColors.primary : subjectColor(q.subjectId),
              size: 40,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(detail, style: tt.bodySmall),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(q.isExam ? fmtNet(q.net) : '%${(q.accuracy * 100).round()}', style: tt.titleMedium),
                Text(q.isExam ? 'net' : 'doğru', style: tt.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Yeni soru seti ya da deneme kaydı.
Future<void> showQuizEditor(BuildContext context, {String? subjectId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _QuizEditor(subjectId: subjectId),
  );
}

class _QuizEditor extends StatefulWidget {
  const _QuizEditor({this.subjectId});
  final String? subjectId;

  @override
  State<_QuizEditor> createState() => _QuizEditorState();
}

class _QuizEditorState extends State<_QuizEditor> {
  bool _exam = false;
  late String? _subjectId = widget.subjectId;
  DateTime _date = DateTime.now();
  final _label = TextEditingController();
  final _correct = TextEditingController();
  final _wrong = TextEditingController();
  final _blank = TextEditingController();
  String? _error;

  @override
  void dispose() {
    for (final c in [_label, _correct, _wrong, _blank]) {
      c.dispose();
    }
    super.dispose();
  }

  int _n(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;

  void _save() {
    final d = _n(_correct), y = _n(_wrong), b = _n(_blank);
    if (d + y + b == 0) {
      setState(() => _error = 'Doğru, yanlış ya da boş sayısını yaz');
      return;
    }
    if (d + y + b > 2000) {
      setState(() => _error = 'Tek kayıtta en fazla 2000 soru');
      return;
    }
    final now = DateTime.now();
    final date = dayKey(_date) == dayKey(now) ? now : DateTime(_date.year, _date.month, _date.day, 12);
    context.read<AppStore>().addQuiz(QuizLog(
          id: newId(),
          date: date,
          kind: _exam ? 'deneme' : 'soru',
          subjectId: _exam ? null : _subjectId,
          label: _label.text.trim(),
          correct: d,
          wrong: y,
          blank: b,
        ));
    Navigator.pop(context);
    snack(context, _exam ? 'Deneme kaydedildi · net ${fmtNet(d - y / 4)}' : '${d + y + b} soru kaydedildi');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final tt = Theme.of(context).textTheme;
    final d = _n(_correct), y = _n(_wrong), b = _n(_blank);
    Widget num(TextEditingController c, String label) => Expanded(
          child: TextField(
            controller: c,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
            textAlign: TextAlign.center,
            decoration: InputDecoration(labelText: label),
            onChanged: (_) => setState(() => _error = null),
          ),
        );

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Soru kaydı', style: tt.titleLarge),
            const SizedBox(height: 14),
            PillToggle<bool>(
              options: const [
                (false, 'Soru seti', Icons.quiz_outlined),
                (true, 'Deneme', Icons.assignment_outlined),
              ],
              value: _exam,
              onChanged: (v) => setState(() => _exam = v),
            ),
            const SizedBox(height: 14),
            if (!_exam)
              InputDecorator(
                decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4)),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    isExpanded: true,
                    value: _subjectId,
                    borderRadius: BorderRadius.circular(16),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('Karışık')),
                      for (final x in s.subjects) DropdownMenuItem<String?>(value: x.id, child: Text(x.name)),
                    ],
                    onChanged: (v) => setState(() => _subjectId = v),
                  ),
                ),
              ),
            if (!_exam) const SizedBox(height: 12),
            TextField(
              controller: _label,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: _exam ? 'Deneme adı (isteğe bağlı)' : 'Kaynak / konu (isteğe bağlı)'),
            ),
            const SizedBox(height: 12),
            Row(children: [num(_correct, 'Doğru'), const SizedBox(width: 10), num(_wrong, 'Yanlış'), const SizedBox(width: 10), num(_blank, 'Boş')]),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: tt.bodySmall?.copyWith(color: AppColors.red)),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    d + y + b == 0
                        ? ''
                        : _exam
                            ? '${d + y + b} soru · net ${fmtNet(d - y / 4)}'
                            : '${d + y + b} soru · %${d + y == 0 ? 0 : (d * 100 / (d + y)).round()} doğru',
                    style: tt.titleSmall,
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.event_rounded, size: 18),
                  label: Text(dayKey(_date) == dayKey(DateTime.now()) ? 'Bugün' : DateFormat('d MMM').format(_date)),
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(now.year - 2),
                      lastDate: now,
                    );
                    if (picked != null) setState(() => _date = picked);
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _save, child: const Text('Kaydet')),
          ],
        ),
      ),
    );
  }
}
