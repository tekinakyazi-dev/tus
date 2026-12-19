import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'exams_screen.dart';
import 'topic_detail_screen.dart';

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
    final c30 = recent.fold<int>(0, (a, q) => a + q.allCorrect);
    final w30 = recent.fold<int>(0, (a, q) => a + q.allWrong);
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
    final weakTopics = s.weakTopicsByQuestions();
    final estK = ScoreEstimator.fit(exams, (q) => q.kScore);
    final estT = ScoreEstimator.fit(exams, (q) => q.tScore);
    final splitExams = exams.where((q) => q.split).length;
    final scored = exams.where((q) => q.split && (q.kScore != null || q.tScore != null)).length;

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
          if (weakTopics.isNotEmpty) ...[
            const SectionTitle('Zayıf alt başlıklar · son 60 gün'),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final (t, acc, n) in weakTopics.take(8))
                    ListTile(
                      leading: IconBadge(subjectIcon(t.subjectId), color: subjectColor(t.subjectId), size: 36),
                      title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${s.subject(t.subjectId)?.name ?? ''} · $n soru'),
                      trailing: Text('%${(acc * 100).round()}',
                          style: tt.titleSmall?.copyWith(color: AppColors.red)),
                      onTap: () => push(context, TopicDetailScreen(topicId: t.id)),
                    ),
                ],
              ),
            ),
          ],
          if (exams.isEmpty)
            AppCard(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(14),
              onTap: () => push(context, const ExamListScreen()),
              child: Row(
                children: [
                  const IconBadge(Icons.assignment_rounded, color: AppColors.primary, size: 44),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Çözdüğüm denemeler', style: tt.titleMedium),
                        Text('Tarih, ders ders netler ve tekrar edilecek konular', style: tt.bodySmall),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: p.muted),
                ],
              ),
            ),
          if (exams.isNotEmpty) ...[
            SectionTitle(
              'Çözdüğüm denemeler',
              trailing: TextButton(
                onPressed: () => push(context, const ExamListScreen()),
                child: Text('Tümü · ${exams.length}'),
              ),
            ),
            _ExamTrend(exams: exams.take(10).toList().reversed.toList()),
            _EstimateCard(estK: estK, estT: estT, splitExams: splitExams, scored: scored, last: exams.first),
            for (final q in exams.take(5)) _LogTile(log: q, estK: estK, estT: estT),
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
  const _LogTile({required this.log, this.estK, this.estT});
  final QuizLog log;
  final ScoreEstimator? estK, estT;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final tt = Theme.of(context).textTheme;
    final q = log;
    final title = q.isExam
        ? (q.label.isEmpty ? 'Deneme' : q.label)
        : [
            s.subject(q.subjectId)?.name ?? 'Karışık',
            if (s.topic(q.topicId) != null) s.topic(q.topicId)!.title,
            if (q.label.isNotEmpty) q.label,
          ].join(' · ');
    final date = DateFormat('d MMM').format(q.date);
    String score(String name, double? real, ScoreEstimator? est) {
      if (real != null) return '$name ${fmtNet(real)}';
      if (est != null && q.split) return '$name ≈${est.predict(q.basicNet, q.clinicalNet).toStringAsFixed(1).replaceAll('.', ',')}';
      return '';
    }

    final scores = q.isExam ? [score('K', q.kScore, estK), score('T', q.tScore, estT)].where((x) => x.isNotEmpty).join(' · ') : '';
    final detail = q.isExam && q.split
        ? '$date · Temel ${fmtNet(q.basicNet)} · Klinik ${fmtNet(q.clinicalNet)}${scores.isEmpty ? '' : '\n$scores'}'
        : '$date · ${q.allCorrect} D  ${q.allWrong} Y  ${q.total - q.allCorrect - q.allWrong} B${scores.isEmpty ? '' : ' · $scores'}';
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
        onTap: q.isExam ? () => push(context, ExamDetailScreen(examId: q.id)) : null,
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

class _EstimateCard extends StatelessWidget {
  const _EstimateCard({
    required this.estK,
    required this.estT,
    required this.splitExams,
    required this.scored,
    required this.last,
  });
  final ScoreEstimator? estK, estT;
  final int splitExams, scored;
  final QuizLog last;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final String text;
    if (estK == null && estT == null) {
      final need = ScoreEstimator.minSamples - scored;
      text = splitExams == 0
          ? 'Denemeleri temel ve klinik ayrı girersen iki neti ayrı görürsün. Yayının verdiği K/T puanını da yazarsan '
              '${ScoreEstimator.minSamples} denemeden sonra netlerinden tahmini puan hesaplarım.'
          : 'Tahmini puan için yayının verdiği K ya da T puanıyla girilmiş ${need > 0 ? '$need deneme daha' : 'birbirinden farklı netli denemeler'} gerekiyor.';
    } else {
      String f(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
      final parts = [
        if (estK != null && last.split) 'K ≈ ${f(estK!.predict(last.basicNet, last.clinicalNet))}',
        if (estT != null && last.split) 'T ≈ ${f(estT!.predict(last.basicNet, last.clinicalNet))}',
      ];
      text = '${parts.isEmpty ? 'Tahmin hazır.' : 'Son denemen için ${parts.join(', ')}.'} '
          'Bu, kendi ${estK?.samples ?? estT!.samples} denemenin yayın puanlarından çıkarılmış kaba bir tahmin; '
          'ÖSYM puanı her sınavın ortalamasına göre hesaplar, gerçek puan farklı olabilir.';
    }
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconBadge(Icons.insights_rounded, color: AppColors.violet, size: 36),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: tt.bodySmall?.copyWith(height: 1.5))),
        ],
      ),
    );
  }
}

/// Yeni soru seti ya da deneme kaydı.
Future<void> showQuizEditor(BuildContext context, {String? subjectId, String? topicId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _QuizEditor(subjectId: subjectId, topicId: topicId),
  );
}

class _QuizEditor extends StatefulWidget {
  const _QuizEditor({this.subjectId, this.topicId});
  final String? subjectId;
  final String? topicId;

  @override
  State<_QuizEditor> createState() => _QuizEditorState();
}

class _QuizEditorState extends State<_QuizEditor> {
  bool _exam = false;
  late String? _subjectId = widget.subjectId;
  late String? _topicId = widget.topicId;
  DateTime _date = DateTime.now();
  final _label = TextEditingController();
  final _correct = TextEditingController();
  final _wrong = TextEditingController();
  final _blank = TextEditingController();
  final _cCorrect = TextEditingController();
  final _cWrong = TextEditingController();
  final _cBlank = TextEditingController();
  final _k = TextEditingController();
  final _t = TextEditingController();
  String? _error;

  List<TextEditingController> get _all => [_label, _correct, _wrong, _blank, _cCorrect, _cWrong, _cBlank, _k, _t];

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  int _n(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;
  double? _score(TextEditingController c) {
    final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
    return v == null || v <= 0 || v > 120 ? null : v;
  }

  void _save() {
    final d = _n(_correct), y = _n(_wrong), b = _n(_blank);
    final cd = _exam ? _n(_cCorrect) : 0, cy = _exam ? _n(_cWrong) : 0, cb = _exam ? _n(_cBlank) : 0;
    final total = d + y + b + cd + cy + cb;
    if (total == 0) {
      setState(() => _error = 'Doğru, yanlış ya da boş sayısını yaz');
      return;
    }
    if (total > 2000) {
      setState(() => _error = 'Tek kayıtta en fazla 2000 soru');
      return;
    }
    for (final c in [_k, _t]) {
      if (c.text.trim().isNotEmpty && _score(c) == null) {
        setState(() => _error = 'Puanı 0 ile 120 arasında yaz (ör. 54,3)');
        return;
      }
    }
    final now = DateTime.now();
    final date = dayKey(_date) == dayKey(now) ? now : DateTime(_date.year, _date.month, _date.day, 12);
    final log = QuizLog(
      id: newId(),
      date: date,
      kind: _exam ? 'deneme' : 'soru',
      subjectId: _exam ? null : _subjectId,
      topicId: _exam || _subjectId == null ? null : _topicId,
      label: _label.text.trim(),
      correct: d,
      wrong: y,
      blank: b,
      split: _exam,
      clinicalCorrect: cd,
      clinicalWrong: cy,
      clinicalBlank: cb,
      kScore: _exam ? _score(_k) : null,
      tScore: _exam ? _score(_t) : null,
    );
    context.read<AppStore>().addQuiz(log);
    Navigator.pop(context);
    snack(context, _exam ? 'Deneme kaydedildi · net ${fmtNet(log.net)}' : '$total soru kaydedildi');
  }

  Future<void> _pickTopic() async {
    final s = context.read<AppStore>();
    final sub = s.subject(_subjectId);
    if (sub == null) return;
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TopicPickerSheet(subject: sub),
    );
    if (id != null) setState(() => _topicId = id.isEmpty ? null : id);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final tt = Theme.of(context).textTheme;
    final d = _n(_correct), y = _n(_wrong), b = _n(_blank);
    final cd = _n(_cCorrect), cy = _n(_cWrong), cb = _n(_cBlank);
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
    Widget row(String? title, TextEditingController a, TextEditingController b2, TextEditingController c) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[Text(title, style: tt.labelMedium), const SizedBox(height: 6)],
            Row(children: [num(a, 'Doğru'), const SizedBox(width: 10), num(b2, 'Yanlış'), const SizedBox(width: 10), num(c, 'Boş')]),
          ],
        );
    Widget scoreField(TextEditingController c, String label) => Expanded(
          child: TextField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')), LengthLimitingTextInputFormatter(6)],
            textAlign: TextAlign.center,
            decoration: InputDecoration(labelText: label),
            onChanged: (_) => setState(() => _error = null),
          ),
        );
    final topicName = s.topic(_topicId)?.title;
    final total = d + y + b + (_exam ? cd + cy + cb : 0);
    final summary = total == 0
        ? ''
        : _exam
            ? 'Temel ${fmtNet(d - y / 4)} · Klinik ${fmtNet(cd - cy / 4)} · toplam ${fmtNet(d + cd - (y + cy) / 4)} net'
            : '$total soru · %${d + y == 0 ? 0 : (d * 100 / (d + y)).round()} doğru';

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
            if (!_exam) ...[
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
                    onChanged: (v) => setState(() {
                      if (v != _subjectId) _topicId = null;
                      _subjectId = v;
                    }),
                  ),
                ),
              ),
              if (_subjectId != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48), alignment: Alignment.centerLeft),
                    onPressed: _pickTopic,
                    icon: const Icon(Icons.subdirectory_arrow_right_rounded, size: 20),
                    label: Text(topicName ?? 'Alt başlık seç (isteğe bağlı)',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _label,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: _exam ? 'Deneme adı (isteğe bağlı)' : 'Kaynak (isteğe bağlı)'),
            ),
            const SizedBox(height: 12),
            if (_exam) ...[
              FilledButton.tonalIcon(
                onPressed: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  nav.push(MaterialPageRoute(builder: (_) => const ExamEditorScreen()));
                },
                icon: const Icon(Icons.table_rows_rounded),
                label: const Text('Ders ders net gir'),
              ),
              const SizedBox(height: 6),
              Text('Ya da sadece temel ve klinik toplamlarını yaz:', style: tt.bodySmall),
              const SizedBox(height: 8),
              row('Temel Tıp Bilimleri', _correct, _wrong, _blank),
              const SizedBox(height: 12),
              row('Klinik Tıp Bilimleri', _cCorrect, _cWrong, _cBlank),
              const SizedBox(height: 12),
              Text('Yayının verdiği puan (isteğe bağlı)', style: tt.labelMedium),
              const SizedBox(height: 6),
              Row(children: [scoreField(_k, 'K puanı'), const SizedBox(width: 10), scoreField(_t, 'T puanı')]),
            ] else
              row(null, _correct, _wrong, _blank),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: tt.bodySmall?.copyWith(color: AppColors.red)),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: Text(summary, style: tt.titleSmall)),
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

/// Bir dersin alt başlıklarından birini seçtirir (aramalı).
class TopicPickerSheet extends StatefulWidget {
  const TopicPickerSheet({super.key, required this.subject});
  final Subject subject;

  @override
  State<TopicPickerSheet> createState() => _TopicPickerState();
}

class _TopicPickerState extends State<TopicPickerSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = trLower(_q.trim());
    final list = widget.subject.topics
        .where((t) => q.isEmpty || trLower(t.title).contains(q) || trLower(t.section ?? '').contains(q))
        .toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.75,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8 + MediaQuery.of(context).viewInsets.bottom * 0),
            child: TextField(
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Alt başlık ara', prefixIcon: Icon(Icons.search_rounded)),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.clear_rounded),
            title: const Text('Alt başlık yok'),
            onTap: () => Navigator.pop(context, ''),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (_, i) => ListTile(
                title: Text(list[i].title),
                subtitle: list[i].section == null ? null : Text(list[i].section!, maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.pop(context, list[i].id),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
