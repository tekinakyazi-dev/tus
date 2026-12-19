import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'questions_screen.dart';
import 'topic_detail_screen.dart';

String _f(double v) => fmtNet(v);

/// Bu oranın altındaki dersler tekrar için önerilir (net / soru).
const _weakRate = 0.5;

/// "Çözdüğüm denemeler": tüm denemeler, en yenisi üstte.
class ExamListScreen extends StatelessWidget {
  const ExamListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tt = Theme.of(context).textTheme;
    final exams = s.quizLogs.where((q) => q.isExam).toList()..sort((a, b) => b.date.compareTo(a.date));
    final rates = s.examSubjectRates();
    final weakSubjects = rates.entries.where((e) => e.value < _weakRate).toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    return Scaffold(
      appBar: AppBar(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => push(context, const ExamEditorScreen()),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Deneme ekle'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
        children: [
          PageHeader(
            subtitle: exams.isEmpty ? 'Ders ders netlerin burada' : '${exams.length} deneme',
            title: 'Çözdüğüm denemeler',
          ),
          if (exams.isEmpty)
            const EmptyState(
              icon: Icons.assignment_outlined,
              title: 'Henüz deneme yok',
              text: 'Çözdüğün denemeyi tarihiyle ve ders ders netleriyle ekle. Her denemenin içine o denemeden '
                  'tekrar etmen gereken dersleri ve konuları yazarsın.',
            ),
          if (weakSubjects.isNotEmpty)
            AppCard(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const IconBadge(Icons.trending_down_rounded, color: AppColors.red, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Son denemelerinde en çok zorlandığın dersler: '
                      '${weakSubjects.take(3).map((e) => s.subject(e.key)?.name ?? '').join(', ')}.',
                      style: tt.bodySmall?.copyWith(height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          for (final q in exams) _ExamTile(exam: q),
        ],
      ),
    );
  }
}

class _ExamTile extends StatelessWidget {
  const _ExamTile({required this.exam});
  final QuizLog exam;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final q = exam;
    final review = q.reviewTopicIds.length + q.reviewSubjectIds.length;
    final parts = [
      DateFormat('d MMMM y').format(q.date),
      if (q.split) 'Temel ${_f(q.basicNet)} · Klinik ${_f(q.clinicalNet)}',
      if (review > 0) '$review tekrar',
    ];
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
      onTap: () => push(context, ExamDetailScreen(examId: q.id)),
      child: Row(
        children: [
          const IconBadge(Icons.assignment_rounded, color: AppColors.primary, size: 42),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(q.label.isEmpty ? 'Deneme' : q.label, style: tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(parts.join(' · '), style: tt.bodySmall, maxLines: 2),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(_f(q.net), style: tt.titleMedium),
              Text('net', style: tt.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bir denemenin içi: tarih, ders ders netler, tekrar edilecek dersler ve konular.
class ExamDetailScreen extends StatelessWidget {
  const ExamDetailScreen({super.key, required this.examId});
  final String examId;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final q = s.quizById(examId);
    if (q == null) {
      return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.search_off_rounded, title: 'Deneme bulunamadı'));
    }
    final tt = Theme.of(context).textTheme;
    final p = context.pal;
    final rows = [...q.subjects]
      ..sort((a, b) {
        int idx(String id) => s.subjects.indexWhere((x) => x.id == id);
        return idx(a.subjectId).compareTo(idx(b.subjectId));
      });
    final suggested = rows
        .where((x) => x.netRate != null && x.netRate! < _weakRate && !q.reviewSubjectIds.contains(x.subjectId))
        .toList();

    void setReview({List<String>? topics, List<String>? subjects}) =>
        s.updateQuiz(q.withReview(topics: topics, subjectIds: subjects));

    Future<void> addTopic() async {
      final sid = await showModalBottomSheet<String>(
        context: context,
        builder: (c) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Hangi dersten?')),
              for (final x in s.subjects)
                ListTile(
                  leading: Icon(subjectIcon(x.id), color: subjectColor(x.id)),
                  title: Text(x.name),
                  onTap: () => Navigator.pop(c, x.id),
                ),
            ],
          ),
        ),
      );
      final sub = s.subject(sid);
      if (sub == null || !context.mounted) return;
      final tid = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        builder: (_) => TopicPickerSheet(subject: sub),
      );
      if (tid == null || tid.isEmpty || q.reviewTopicIds.contains(tid)) return;
      setReview(topics: [...q.reviewTopicIds, tid]);
    }

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Düzenle',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => push(context, ExamEditorScreen(exam: q)),
          ),
          IconButton(
            tooltip: 'Sil',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              final ok = await confirmDialog(context, 'Deneme silinsin mi?', 'Netler ve tekrar listesi de silinir.');
              if (!ok || !context.mounted) return;
              Navigator.pop(context);
              s.deleteQuiz(q);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
        children: [
          Text(DateFormat('d MMMM y, EEEE').format(q.date), style: tt.bodySmall),
          const SizedBox(height: 4),
          Text(q.label.isEmpty ? 'Deneme' : q.label, style: tt.headlineMedium),
          const SizedBox(height: 14),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _Big('Toplam', _f(q.net)),
                if (q.split) ...[
                  _Big('Temel', _f(q.basicNet)),
                  _Big('Klinik', _f(q.clinicalNet)),
                ],
                if (q.kScore != null) _Big('K', _f(q.kScore!)),
                if (q.tScore != null) _Big('T', _f(q.tScore!)),
              ],
            ),
          ),
          SectionTitle('Ders ders netler', trailingText: rows.isEmpty ? null : '${q.total} soru'),
          if (rows.isEmpty)
            AppCard(
              padding: const EdgeInsets.all(16),
              onTap: () => push(context, ExamEditorScreen(exam: q)),
              child: Text('Bu denemeye yalnız toplam net girilmiş. Ders ders girmek için dokun.', style: tt.bodySmall),
            )
          else
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) Divider(indent: 64, color: p.border),
                    _SubjectRow(s: s, r: rows[i]),
                  ],
                ],
              ),
            ),
          SectionTitle(
            'Tekrar etmem gerekenler',
            trailing: TextButton.icon(
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Konu ekle'),
              onPressed: addTopic,
            ),
          ),
          if (suggested.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final x in suggested)
                    ActionChip(
                      avatar: const Icon(Icons.add_rounded, size: 18),
                      label: Text('${s.subject(x.subjectId)?.name ?? ''} · net %${(x.netRate! * 100).round()}'),
                      onPressed: () => setReview(subjects: [...q.reviewSubjectIds, x.subjectId]),
                    ),
                ],
              ),
            ),
          if (q.reviewSubjectIds.isEmpty && q.reviewTopicIds.isEmpty)
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Text(
                suggested.isNotEmpty
                    ? 'Netin düşük kalan dersleri yukarıdan ekleyebilir, yanlış yaptığın konuları "Konu ekle" ile seçebilirsin.'
                    : 'Bu denemede yanlış yaptığın ya da emin olamadığın konuları "Konu ekle" ile seç; konu sayfasına buradan gidersin.',
                style: tt.bodySmall?.copyWith(height: 1.5),
              ),
            )
          else
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final sid in q.reviewSubjectIds)
                    ListTile(
                      leading: IconBadge(subjectIcon(sid), color: subjectColor(sid), size: 36),
                      title: Text(s.subject(sid)?.name ?? 'Silinmiş ders'),
                      subtitle: const Text('Dersin tamamı'),
                      trailing: IconButton(
                        tooltip: 'Listeden çıkar',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setReview(subjects: [...q.reviewSubjectIds]..remove(sid)),
                      ),
                    ),
                  for (final tid in q.reviewTopicIds)
                    Builder(builder: (context) {
                      final t = s.topic(tid);
                      return ListTile(
                        leading: IconBadge(subjectIcon(t?.subjectId), color: subjectColor(t?.subjectId), size: 36),
                        title: Text(t?.title ?? 'Silinmiş konu'),
                        subtitle: Text([
                          s.subject(t?.subjectId)?.name ?? '',
                          if (t != null && t.reviewedToday) 'bugün tekrar edildi',
                        ].where((x) => x.isNotEmpty).join(' · ')),
                        onTap: t == null ? null : () => push(context, TopicDetailScreen(topicId: t.id)),
                        trailing: IconButton(
                          tooltip: 'Listeden çıkar',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setReview(topics: [...q.reviewTopicIds]..remove(tid)),
                        ),
                      );
                    }),
                ],
              ),
            ),
          if (q.reviewSubjectIds.isNotEmpty || q.reviewTopicIds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
                onPressed: () {
                  final n = s.addExamReviewToPlan(q);
                  snack(context, n == 0 ? 'Hepsi bugünün planında zaten var' : '$n görev bugünün planına eklendi');
                },
                icon: const Icon(Icons.event_available_rounded),
                label: const Text('Bugünün planına ekle'),
              ),
            ),
          const SectionTitle('Notlarım'),
          _NoteField(exam: q),
        ],
      ),
    );
  }
}

class _Big extends StatelessWidget {
  const _Big(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          Text(value, style: tt.titleLarge),
          Text(label, style: tt.bodySmall),
        ],
      ),
    );
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.s, required this.r});
  final AppStore s;
  final ExamSubject r;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final rate = r.netRate;
    final color = rate == null ? AppColors.primary : (rate < _weakRate ? AppColors.red : (rate < 0.7 ? AppColors.amber : AppColors.green));
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
      child: Row(
        children: [
          IconBadge(subjectIcon(r.subjectId), color: subjectColor(r.subjectId), size: 36),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(s.subject(r.subjectId)?.name ?? 'Ders', style: tt.titleSmall)),
                    Text('${_f(r.net)} net', style: tt.titleSmall?.copyWith(color: color)),
                  ],
                ),
                const SizedBox(height: 3),
                Text('${r.correct} D · ${r.wrong} Y · ${r.blank} B', style: tt.bodySmall),
                const SizedBox(height: 6),
                SoftBar(value: rate == null || rate < 0 ? 0 : rate, color: color),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteField extends StatefulWidget {
  const _NoteField({required this.exam});
  final QuizLog exam;

  @override
  State<_NoteField> createState() => _NoteFieldState();
}

class _NoteFieldState extends State<_NoteField> {
  late final _c = TextEditingController(text: widget.exam.note);
  late final AppStore _s;

  @override
  void initState() {
    super.initState();
    _s = context.read<AppStore>();
  }

  @override
  void dispose() {
    _save();
    _c.dispose();
    super.dispose();
  }

  void _save() {
    final s = _s;
    final q = s.quizById(widget.exam.id);
    if (q != null && q.note != _c.text.trim()) s.updateQuiz(q.withReview(note: _c.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      minLines: 3,
      maxLines: 8,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(hintText: 'Bu denemede dikkat etmem gerekenler, tuzak sorular…'),
      onEditingComplete: _save,
      onTapOutside: (_) {
        FocusScope.of(context).unfocus();
        _save();
      },
    );
  }
}

/// Deneme ekle / düzenle: tarih, ad, ders ders doğru-yanlış-boş, yayının verdiği puan.
class ExamEditorScreen extends StatefulWidget {
  const ExamEditorScreen({super.key, this.exam});
  final QuizLog? exam;

  @override
  State<ExamEditorScreen> createState() => _ExamEditorScreenState();
}

class _ExamEditorScreenState extends State<ExamEditorScreen> {
  late DateTime _date = widget.exam?.date ?? DateTime.now();
  late final _label = TextEditingController(text: widget.exam?.label ?? '');
  late final _k = TextEditingController(text: widget.exam?.kScore == null ? '' : _f(widget.exam!.kScore!));
  late final _t = TextEditingController(text: widget.exam?.tScore == null ? '' : _f(widget.exam!.tScore!));
  final Map<String, List<TextEditingController>> _c = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppStore>();
    final old = {for (final x in widget.exam?.subjects ?? const <ExamSubject>[]) x.subjectId: x};
    for (final sub in s.subjects) {
      final o = old[sub.id];
      String v(int? n) => n == null || n == 0 ? '' : '$n';
      _c[sub.id] = [
        TextEditingController(text: v(o?.correct)),
        TextEditingController(text: v(o?.wrong)),
        TextEditingController(text: v(o?.blank)),
      ];
    }
  }

  @override
  void dispose() {
    for (final l in _c.values) {
      for (final c in l) {
        c.dispose();
      }
    }
    _label.dispose();
    _k.dispose();
    _t.dispose();
    super.dispose();
  }

  int _n(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;
  double? _score(TextEditingController c) {
    final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
    return v == null || v <= 0 || v > 120 ? null : v;
  }

  List<ExamSubject> _subjects() => [
        for (final e in _c.entries)
          if (_n(e.value[0]) + _n(e.value[1]) + _n(e.value[2]) > 0)
            ExamSubject(e.key, correct: _n(e.value[0]), wrong: _n(e.value[1]), blank: _n(e.value[2])),
      ];

  void _save() {
    final s = context.read<AppStore>();
    final subs = _subjects();
    if (subs.isEmpty) {
      setState(() => _error = 'En az bir dersin doğru, yanlış ya da boş sayısını yaz');
      return;
    }
    if (subs.fold<int>(0, (a, x) => a + x.total) > 2000) {
      setState(() => _error = 'Tek denemede en fazla 2000 soru');
      return;
    }
    for (final c in [_k, _t]) {
      if (c.text.trim().isNotEmpty && _score(c) == null) {
        setState(() => _error = 'Puanı 0 ile 120 arasında yaz (ör. 54,3)');
        return;
      }
    }
    final old = widget.exam;
    final now = DateTime.now();
    final date = old != null && dayKey(old.date) == dayKey(_date)
        ? old.date
        : (dayKey(_date) == dayKey(now) ? now : DateTime(_date.year, _date.month, _date.day, 12));
    final q = QuizLog.exam(
      id: old?.id ?? newId(),
      date: date,
      subjects: subs,
      groupOf: (id) => s.subject(id)?.group ?? 'temel',
      label: _label.text.trim(),
      kScore: _score(_k),
      tScore: _score(_t),
      reviewTopicIds: old?.reviewTopicIds ?? const [],
      reviewSubjectIds: old?.reviewSubjectIds ?? const [],
      note: old?.note ?? '',
    );
    s.updateQuiz(q);
    if (old == null) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ExamDetailScreen(examId: q.id)));
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final tt = Theme.of(context).textTheme;
    final subs = _subjects();
    var basic = 0.0, clinical = 0.0;
    for (final x in subs) {
      if (s.subject(x.subjectId)?.group == 'klinik') {
        clinical += x.net;
      } else {
        basic += x.net;
      }
    }

    Widget num(TextEditingController c, String hint) => SizedBox(
          width: 52,
          child: TextField(
            controller: c,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
            decoration: InputDecoration(hintText: hint, contentPadding: const EdgeInsets.symmetric(vertical: 10)),
            onChanged: (_) => setState(() => _error = null),
          ),
        );

    Widget group(String title, String g) {
      final list = s.subjects.where((x) => x.group == g).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(title, trailingText: '${_f(g == 'klinik' ? clinical : basic)} net'),
          AppCard(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Column(
              children: [
                for (final x in list)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(subjectIcon(x.id), color: subjectColor(x.id), size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text(x.name, style: tt.bodyMedium, maxLines: 2)),
                        num(_c[x.id]![0], 'D'),
                        const SizedBox(width: 6),
                        num(_c[x.id]![1], 'Y'),
                        const SizedBox(width: 6),
                        num(_c[x.id]![2], 'B'),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.exam == null ? 'Yeni deneme' : 'Denemeyi düzenle'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              onPressed: _save,
              child: const Text('Kaydet'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          TextField(
            controller: _label,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Deneme adı (ör. 3. genel deneme)'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48), alignment: Alignment.centerLeft),
            icon: const Icon(Icons.event_rounded, size: 20),
            label: Text(DateFormat('d MMMM y, EEEE').format(_date)),
            onPressed: () async {
              final now = DateTime.now();
              final d = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(now.year - 3),
                lastDate: now,
              );
              if (d != null) setState(() => _date = d);
            },
          ),
          group('Temel Tıp Bilimleri', 'temel'),
          group('Klinik Tıp Bilimleri', 'klinik'),
          const SectionTitle('Yayının verdiği puan (isteğe bağlı)'),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _k,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'K puanı'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _t,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'T puanı'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_error != null) Text(_error!, style: tt.bodySmall?.copyWith(color: AppColors.red)),
          const SizedBox(height: 8),
          Text('Toplam ${_f(basic + clinical)} net · temel ${_f(basic)} · klinik ${_f(clinical)}',
              style: tt.titleSmall, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          FilledButton(onPressed: _save, child: const Text('Kaydet')),
        ],
      ),
    );
  }
}
