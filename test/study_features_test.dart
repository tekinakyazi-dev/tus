import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tus_defterim/models.dart';
import 'package:tus_defterim/store.dart';

void main() {
  late Directory dir;
  late AppStore s;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('tus_ozellik');
    s = AppStore();
    await s.load(dir: dir, ticker: false);
  });
  tearDown(() async {
    await s.flush();
    await dir.delete(recursive: true);
  });

  test('Deneme: temel ve klinik net ayrı hesaplanır, eski kayıtlar bozulmaz', () {
    final q = QuizLog(
      id: 'd',
      date: DateTime(2026, 12, 1),
      kind: 'deneme',
      split: true,
      correct: 70,
      wrong: 20,
      blank: 30,
      clinicalCorrect: 80,
      clinicalWrong: 16,
      clinicalBlank: 24,
    );
    expect(q.basicNet, 65);
    expect(q.clinicalNet, 76);
    expect(q.net, 141);
    expect(q.total, 240);
    final back = QuizLog.fromJson(q.toJson());
    expect(back.clinicalNet, 76);
    // Bölünmemiş eski deneme kaydı aynı okunur.
    final old = QuizLog.fromJson({'id': 'o', 'date': '2026-11-01T10:00:00.000', 'kind': 'deneme', 'correct': 100, 'wrong': 40});
    expect(old.split, isFalse);
    expect(old.net, 90);
  });

  test('Tahmini puan kendi denemelerinden öğrenilir, az veriyle tahmin yapılmaz', () {
    double k(double t, double c) => 20 + 0.15 * t + 0.25 * c; // bilinen bir ilişki
    final logs = <QuizLog>[];
    final nets = [(40, 50), (55, 60), (60, 80), (70, 65), (50, 90)];
    for (var i = 0; i < nets.length; i++) {
      final (t, c) = nets[i];
      logs.add(QuizLog(
        id: '$i',
        date: DateTime(2026, 11, i + 1),
        kind: 'deneme',
        split: true,
        correct: t,
        clinicalCorrect: c,
        kScore: k(t.toDouble(), c.toDouble()),
      ));
    }
    expect(ScoreEstimator.fit(logs.take(3).toList(), (q) => q.kScore), isNull);
    final est = ScoreEstimator.fit(logs, (q) => q.kScore)!;
    expect(est.predict(65, 70), closeTo(k(65, 70), 0.1));
    expect(ScoreEstimator.fit(logs, (q) => q.tScore), isNull);
  });

  test('Alt başlığa bağlı sorular: konu özeti ve zayıf alt başlıklar', () {
    final t = s.subjects.first.topics[3];
    final other = s.subjects.first.topics[4];
    s.addQuiz(QuizLog(id: 'a', date: DateTime.now(), subjectId: t.subjectId, topicId: t.id, correct: 4, wrong: 8));
    s.addQuiz(QuizLog(id: 'b', date: DateTime.now(), subjectId: t.subjectId, topicId: other.id, correct: 18, wrong: 2));
    expect(s.topicQuestionStats(t.id), (12, 4, 8));
    final weak = s.weakTopicsByQuestions();
    expect(weak.map((w) => w.$1.id), [t.id]);
  });

  test('Günün soruları: kart ve notlardan gelir, gün içinde aynı kalır, cevaplanınca işlenir', () {
    final t = s.subjects.first.topics.first;
    s.addText(t, 'Brakiyal pleksus: C5-T1 kökleri');
    s.addCard(Flashcard(id: 'c1', topicId: s.subjects[1].topics.first.id, front: 'Soru?', back: 'Cevap'));
    final a = s.dailyItems();
    final b = s.dailyItems();
    expect(a.map((x) => x.id), b.map((x) => x.id));
    expect(a.length, 2);
    final note = a.firstWhere((x) => x.entry != null);
    s.answerDaily(note, false);
    expect(t.level, 1);
    expect(s.isDailyDone(note), isTrue);
    expect(s.dailyDoneCount(), 1);
    final card = a.firstWhere((x) => x.card != null);
    s.answerDaily(card, true);
    expect(card.card!.reviews, 1);
    expect(s.streak, 1);
  });

  test('Kısa notlardan ve açıklamasız fotoğraflardan soru çıkmaz', () {
    final t = s.subjects.first.topics.first;
    s.addText(t, 'kısa');
    expect(s.dailyItems(), isEmpty);
  });
}
