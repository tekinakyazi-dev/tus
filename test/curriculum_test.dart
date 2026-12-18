import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tus_defterim/models.dart';
import 'package:tus_defterim/store.dart';
import 'package:tus_defterim/tus_curriculum.dart';
import 'package:tus_defterim/tus_data.dart';

int _count(String id) => tusCurriculum[id]!.fold<int>(0, (a, s) => a + s.$2.length);

/// İlk sürümün yazdığı dosyaya benzer bir veri (konu listesi sürüm 1).
Map<String, dynamic> _oldData() {
  final subjects = [
    for (final e in legacySeedTopics.entries)
      Subject(id: e.key, name: e.key, group: 'temel', color: 0, topics: [
        for (var i = 0; i < e.value.length; i++) Topic(id: '${e.key}_$i', subjectId: e.key, title: e.value[i]),
      ]),
  ];
  Topic t(String id) => subjects.expand((s) => s.topics).firstWhere((x) => x.id == id);
  final now = DateTime(2026, 12, 1);
  t('biyokimya_8')
    ..entries.add(Entry(id: 'e1', type: 'text', text: 'B12 notum', createdAt: now))
    ..reviews.add(now);
  t('patoloji_0').title = 'Hücre hasarı (benim adım)';
  t('dahiliye_0').starred = true;
  final bio = subjects.firstWhere((s) => s.id == 'biyokimya');
  bio.topics.add(Topic(id: '123', subjectId: 'biyokimya', title: 'Benim konum'));
  bio.topics.add(Topic(id: '456', subjectId: 'biyokimya', title: 'lizozom', entries: [
    Entry(id: 'e2', type: 'photo', image: 'a.jpg', createdAt: now),
  ]));
  return {
    'version': 1,
    'subjects': subjects.map((s) => s.toJson()).toList(),
    'plans': [PlanItem(id: 'p', date: '2026-12-01', title: 'x', subjectId: 'fizyoloji', topicId: 'fizyoloji_1').toJson()],
    'sessions': [],
    'flashcards': [Flashcard(id: 'f', topicId: 'biyokimya_2', front: 'soru').toJson()],
  };
}

void main() {
  test('Excel listesi: 12 ders, 853 alt başlık', () {
    expect(tusSeed.length, 12);
    for (final s in tusSeed) {
      expect(s.sections, isNotEmpty, reason: s.id);
    }
    final total = tusSeed.fold<int>(0, (a, s) => a + _count(s.id));
    expect(total, 853);
  });

  test('Yeni kurulum ana başlıklı konularla başlar', () async {
    final dir = await Directory.systemTemp.createTemp('tus_yeni');
    final s = AppStore();
    await s.load(dir: dir, ticker: false);
    expect(s.subjects.map((x) => x.id), tusSeed.map((x) => x.id));
    expect(s.allTopics.length, 853);
    expect(s.allTopics.every((t) => t.section != null), isTrue);
    expect(s.allTopics.map((t) => t.id).toSet().length, 853);
    expect(s.curriculum, curriculumVersion);
    s.dispose();
  });

  test('Eski veri yeni listeye taşınır, hiçbir not kaybolmaz', () async {
    final dir = await Directory.systemTemp.createTemp('tus_eski');
    final file = File('${dir.path}/tus_data.json');
    await file.writeAsString(jsonEncode(_oldData()));

    final s = AppStore();
    await s.load(dir: dir, ticker: false);

    // Histoloji ve Embriyoloji anatomiden hemen sonra eklenir.
    final ids = s.subjects.map((x) => x.id).toList();
    expect(ids.indexOf('histoloji'), ids.indexOf('anatomi') + 1);
    expect(s.subject('histoloji')!.topics.length, _count('histoloji'));

    // İçinde not ve tekrar olan eski konu aynen kalır.
    final vit = s.topic('biyokimya_8')!;
    expect(vit.title, 'Vitaminler');
    expect(vit.section, isNull);
    expect(vit.entries.single.text, 'B12 notum');
    expect(vit.reviews, hasLength(1));

    // Karta, plana bağlı, adı değişmiş, yıldızlı ya da kullanıcının eklediği konular kalır.
    expect(s.topic('biyokimya_2'), isNotNull);
    expect(s.topic('fizyoloji_1'), isNotNull);
    expect(s.topic('patoloji_0')!.title, 'Hücre hasarı (benim adım)');
    expect(s.topic('dahiliye_0'), isNotNull);
    expect(s.topic('123')!.title, 'Benim konum');

    // Adı bir alt başlıkla aynı olan konu o alt başlığın yerine geçer.
    final liz = s.topic('456')!;
    expect(liz.section, 'Hücre Biyolojisi ve Organeller');
    expect(liz.entries, hasLength(1));
    expect(s.subject('biyokimya')!.topics.where((t) => t.title.toLowerCase() == 'lizozom'), hasLength(1));

    // Hiç dokunulmamış eski hazır konular kalkar.
    expect(s.topic('biyokimya_1'), isNull);
    expect(s.topic('anatomi_14'), isNull);

    // Her derste Excel'deki tüm alt başlıklar var.
    for (final seed in tusSeed) {
      final n = s.subject(seed.id)!.topics.where((t) => t.section != null).length;
      expect(n, _count(seed.id), reason: seed.id);
    }
    expect(s.allTopics.map((t) => t.id).toSet().length, s.allTopics.length);

    // Eski dosyanın yedeği alınır; yeniden açınca ikinci kez taşınmaz.
    expect(await File('${file.path}.yedek_konular_v1').exists(), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final before = s.allTopics.length;
    s.dispose();
    final again = AppStore();
    await again.load(dir: dir, ticker: false);
    expect(again.allTopics.length, before);
    expect(again.topic('456')!.section, 'Hücre Biyolojisi ve Organeller');
    expect(again.curriculum, curriculumVersion);
    again.dispose();
  });
}
