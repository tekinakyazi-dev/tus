import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tus_defterim/models.dart';
import 'package:tus_defterim/notifications.dart';
import 'package:tus_defterim/store.dart';

final _opened = <AppStore>[];

Future<AppStore> _open(Directory dir) async {
  final s = AppStore();
  await s.load(dir: dir, ticker: false);
  _opened.add(s);
  return s;
}

Topic _first(AppStore s) => s.subjects.first.topics.first;

void main() {
  late Directory root;
  setUp(() async => root = await Directory.systemTemp.createTemp('tus_test'));
  tearDown(() async {
    for (final s in _opened) {
      await s.flush();
    }
    _opened.clear();
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('Ana dosya bozulursa son sağlam kopyadan geri yüklenir', () async {
    final dir = Directory('${root.path}/a')..createSync();
    final s = await _open(dir);
    s.addText(_first(s), 'Kalp sesleri');
    await s.flush();
    // İkinci açılış sağlam kopyayı (son_iyi) yazar.
    await _open(dir);
    expect(File('${dir.path}/tus_data.json.son_iyi').existsSync(), isTrue);

    File('${dir.path}/tus_data.json').writeAsStringSync('{bozuk');
    final again = await _open(dir);
    expect(_first(again).entries.single.text, 'Kalp sesleri');
    expect(again.loadNotice, isNotNull);
    expect(dir.listSync().any((f) => f.path.contains('.bozuk_')), isTrue);
  });

  test('Kurtarılacak kopya yoksa bozuk dosya silinmeden saklanır ve uyarı verilir', () async {
    final dir = Directory('${root.path}/b')..createSync();
    File('${dir.path}/tus_data.json').writeAsStringSync('{"subjects": 5}');
    final s = await _open(dir);
    expect(s.subjects, isNotEmpty); // hazır ders listesiyle açılır
    expect(s.loadNotice, contains('okunamadı'));
    final broken = dir.listSync().whereType<File>().where((f) => f.path.contains('.bozuk_')).single;
    expect(broken.readAsStringSync(), '{"subjects": 5}');
  });

  test('Yedek alınıp başka telefonda geri yüklenince not, fotoğraf ve soru kaydı gelir', () async {
    final a = Directory('${root.path}/tel1')..createSync();
    final s = await _open(a);
    final t = _first(s);
    s.addText(t, 'Glikojen depo hastalıkları');
    await s.addPhotoBytes(t, utf8.encode('resim'), caption: 'tablo');
    s.addQuiz(QuizLog(id: 'q1', date: DateTime.now(), correct: 30, wrong: 8, blank: 2));
    final (zip, photos) = await s.exportBackup(tempDir: root);
    expect(photos, 1);

    final b = Directory('${root.path}/tel2')..createSync();
    final other = await _open(b);
    other.addText(_first(other), 'eski telefondaki not');
    final n = await other.importBackup(zip, tempDir: root);
    expect(n, 2);
    final got = _first(other);
    expect(got.entries.map((e) => e.text), containsAll(['Glikojen depo hastalıkları', 'tablo']));
    final photo = got.entries.firstWhere((e) => e.isPhoto);
    expect(other.imageFile(photo).readAsStringSync(), 'resim');
    expect(other.quizLogs.single.net, 28);
    // Geri yüklemeden önceki verinin kopyası saklanır.
    expect(b.listSync().any((f) => f.path.contains('ice_aktarma_oncesi')), isTrue);

    // Uygulama yeniden açılınca da aynı veri gelir.
    final reopened = await _open(b);
    expect(_first(reopened).entries.length, 2);
  });

  test('Yedek olmayan dosya geri yüklenmez, mevcut veriye dokunulmaz', () async {
    final dir = Directory('${root.path}/c')..createSync();
    final s = await _open(dir);
    s.addText(_first(s), 'dokunma');
    final junk = File('${root.path}/rastgele.zip')..writeAsStringSync('zip değil');
    await s.flush();
    await expectLater(s.importBackup(junk.path, tempDir: root), throwsA(anything));
    expect(_first(s).entries.single.text, 'dokunma');
  });

  test('Hatırlatma: tekrar zamanı gelen konular sayılır', () async {
    final dir = Directory('${root.path}/d')..createSync();
    final s = await _open(dir);
    final t = _first(s);
    t.entries.add(Entry(id: 'x', type: 'text', text: 'n', createdAt: DateTime.now().subtract(const Duration(days: 3))));
    s.settings.notifHour = 20;
    final plan = Notif.reviewPlan(s, DateTime.now());
    expect(plan, isNotEmpty);
    expect(plan.first.title, contains('1 konunun tekrar zamanı'));
    expect(plan.first.topicId, t.id);
    expect(plan.length, Notif.reviewDays);
  });

  test('Hatırlatma: içerik yoksa bildirim kurulmaz', () async {
    final dir = Directory('${root.path}/e')..createSync();
    final s = await _open(dir);
    expect(Notif.reviewPlan(s, DateTime.now()), isEmpty);
  });

  test('Uygulama kapalıyken biten pomodoro çalışılan saate yazılır', () async {
    final s2 = await _open(Directory('${root.path}/f2')..createSync());
    s2.settings.pomodoroMin = 25;
    final began = DateTime.now().subtract(const Duration(hours: 3));
    s2.timer
      ..pomodoro = true
      ..phase = 'work'
      ..running = true
      ..startedAt = began;
    s2.completePhaseForTest();
    final x = s2.sessions.single;
    expect(x.seconds, 25 * 60);
    expect(x.start.difference(began).inSeconds.abs(), lessThan(2));
    expect(s2.timer.phase, 'break');
  });

  test('Soru kayıtları kaydedilir ve seriye sayılır', () async {
    final dir = Directory('${root.path}/g')..createSync();
    final s = await _open(dir);
    s.addQuiz(QuizLog(id: 'd1', date: DateTime.now(), kind: 'deneme', correct: 120, wrong: 50, blank: 30));
    expect(s.quizLogs.single.net, 107.5);
    expect(fmtNet(107.5), '107,5');
    expect(s.questionsOn(DateTime.now()), 200);
    expect(s.streak, 1);
    await s.flush();
    final again = await _open(dir);
    expect(again.quizLogs.single.isExam, isTrue);
  });
}
