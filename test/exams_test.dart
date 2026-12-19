import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tus_defterim/models.dart';
import 'package:tus_defterim/store.dart';

void main() {
  late Directory dir;
  late AppStore s;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('tus_deneme');
    s = AppStore();
    await s.load(dir: dir, ticker: false);
  });
  tearDown(() async {
    await s.flush();
    await dir.delete(recursive: true);
  });

  QuizLog exam() => QuizLog.exam(
        id: 'd1',
        date: DateTime(2026, 12, 15, 12),
        label: '3. genel deneme',
        groupOf: (id) => s.subject(id)!.group,
        subjects: const [
          ExamSubject('anatomi', correct: 8, wrong: 4, blank: 3),
          ExamSubject('biyokimya', correct: 15, wrong: 2, blank: 1),
          ExamSubject('dahiliye', correct: 30, wrong: 4, blank: 6),
          ExamSubject('pediatri', correct: 10, wrong: 10, blank: 10),
        ],
      );

  test('Ders ders netlerden temel ve klinik toplam hesaplanır', () {
    final q = exam();
    expect(q.basicNet, 23 - 6 / 4);
    expect(q.clinicalNet, 40 - 14 / 4);
    expect(q.total, 103);
    expect(q.subjects.firstWhere((x) => x.subjectId == 'pediatri').net, 7.5);
    final back = QuizLog.fromJson(q.toJson());
    expect(back.subjects.length, 4);
    expect(back.net, q.net);
  });

  test('Tekrar listesi kaydedilir ve bugünün planına eklenir', () async {
    s.addQuiz(exam());
    final t = s.subject('pediatri')!.topics[2];
    s.updateQuiz(s.quizById('d1')!.withReview(topics: [t.id], subjectIds: ['anatomi'], note: 'tuzaklar'));
    expect(s.quizLogs.length, 1);
    final q = s.quizById('d1')!;
    expect(q.reviewTopicIds, [t.id]);
    expect(q.note, 'tuzaklar');
    expect(s.addExamReviewToPlan(q), 2);
    expect(s.addExamReviewToPlan(q), 0); // iki kez eklenmez
    final today = s.plansFor(dayKey(DateTime.now()));
    expect(today.any((p) => p.topicId == t.id), isTrue);
    expect(today.any((p) => p.title.startsWith('Anatomi tekrarı')), isTrue);

    await s.flush();
    final again = AppStore();
    await again.load(dir: dir, ticker: false);
    expect(again.quizById('d1')!.reviewSubjectIds, ['anatomi']);
  });

  test('Son denemelerde zorlanılan dersler bulunur', () {
    s.addQuiz(exam());
    final r = s.examSubjectRates();
    expect(r['pediatri']! < 0.5, isTrue);
    expect(r['biyokimya']! > 0.7, isTrue);
  });
}
