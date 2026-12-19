import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'backup.dart';
import 'models.dart';
import 'notifications.dart';
import 'tus_data.dart';

/// Uygulamanın tüm verisi. Telefonda tek bir JSON dosyasında,
/// fotoğraflar ise uygulama klasöründe saklanır (internet gerekmez).
class AppStore extends ChangeNotifier {
  late Directory imagesDir;
  late File _file;

  List<Subject> subjects = [];
  List<PlanItem> plans = [];
  List<Session> sessions = [];
  Settings settings = Settings();
  TimerData timer = TimerData();
  List<Flashcard> flashcards = [];
  int freezes = 1; // seri dondurma hakkı (en fazla 2)
  List<String> frozenDays = [];
  String? lastFreezeAward;
  Set<String> extraDays = {}; // kart çalışılan günler
  Map<String, String> earnedBadges = {}; // rozet -> kazanıldığı tarih
  int bestStreak = 0;
  int curriculum = curriculumVersion; // konu listesinin sürümü (tus_data.dart)
  List<QuizLog> quizLogs = []; // soru çözümü ve deneme kayıtları
  String? pendingPhotoTopic; // kamera/galeri açıkken uygulama kapanırsa fotoğrafın gideceği konu
  String? dailyDay; // günün sorularının günü
  List<String> dailyDone = []; // bugün cevaplanan günün soruları

  /// Açılışta kullanıcıya bir kez gösterilecek uyarı (ör. veri dosyası geri yüklendi).
  String? loadNotice;

  /// Yeni kazanılan rozetler / kullanılan dondurma (arayüz gösterip temizler)
  final List<String> newBadges = [];
  bool freezeUsedNotice = false;

  /// Her değişiklikten sonra çağrılır (ana ekran widget'ı için).
  static void Function(AppStore store)? onCommit;

  /// Kronometre ekranı her saniye bunu dinler (tüm uygulamayı yeniden çizmemek için).
  final ValueNotifier<int> tick = ValueNotifier(0);
  Timer? _ticker;
  Future<void> _saving = Future.value();

  // ---------------------------------------------------------------- yükleme
  Future<void> load({Directory? dir, bool ticker = true}) async {
    final docs = dir ?? await getApplicationDocumentsDirectory();
    imagesDir = Directory('${docs.path}/tus_images');
    await imagesDir.create(recursive: true);
    _file = File('${docs.path}/tus_data.json');

    var ok = false;
    var fromMain = false;
    if (await _file.exists()) {
      ok = await _tryLoad(_file);
      fromMain = ok;
      if (!ok) {
        // Bozuk dosyayı silmeden yedekle, sonra son sağlam kopyalardan dönmeyi dene.
        final broken = '${_file.path}.bozuk_${DateTime.now().millisecondsSinceEpoch}';
        try {
          await _file.copy(broken);
        } catch (e) {
          debugPrint('Bozuk dosya yedeklenemedi: $e');
        }
        for (final alt in [File('${_file.path}.tmp'), File('${_file.path}.son_iyi')]) {
          if (await alt.exists() && await _tryLoad(alt)) {
            ok = true;
            loadNotice = 'Veri dosyası okunamadı, son sağlam kopyadan geri yüklendi. '
                'Son birkaç değişiklik eksik olabilir.';
            break;
          }
        }
        if (!ok) {
          loadNotice = 'Veri dosyası okunamadı. Bozuk dosya silinmedi, telefonda saklanıyor. '
              'Yedeğin varsa Ayarlar › Yedekle ve geri yükle bölümünden geri dönebilirsin.';
        }
      }
    }
    if (!ok) {
      _seed();
      await _save();
    } else {
      if (curriculum < curriculumVersion) {
        // Yeni konu listesine geçmeden önce eski dosyanın bir kopyasını sakla.
        try {
          await _file.copy('${_file.path}.yedek_konular_v$curriculum');
        } catch (e) {
          debugPrint('Yedek alınamadı: $e');
        }
        migrateCurriculum();
        await _save();
      } else if (!fromMain) {
        await _save();
      }
      // Sağlam açılan dosyanın bir kopyası: ana dosya bozulursa buradan dönülür.
      if (fromMain) {
        try {
          await _saving;
          await _file.copy('${_file.path}.son_iyi');
        } catch (e) {
          debugPrint('Sağlam kopya alınamadı: $e');
        }
      }
    }
    _applyFreezes();
    _checkProgress(announce: false);
    if (ticker) _ticker = Timer.periodic(const Duration(seconds: 1), _onTick);
  }

  /// Dosyayı okur; okunamaz ya da ders listesi boşsa false döner.
  Future<bool> _tryLoad(File f) async {
    try {
      _fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
      return subjects.isNotEmpty;
    } catch (e) {
      debugPrint('Veri okunamadı (${f.path}): $e');
      return false;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    tick.dispose();
    super.dispose();
  }

  void _seed() {
    subjects = [
      for (final s in tusSeed)
        Subject(id: s.id, name: s.name, group: s.group, color: s.color, topics: _curriculumTopics(s)),
    ];
    plans = [];
    sessions = [];
    curriculum = curriculumVersion;
  }

  /// Bir dersin hazır listesindeki tüm alt başlıklar, ana başlıklarıyla birlikte.
  static List<Topic> _curriculumTopics(SubjectSeed s) {
    var n = 0;
    return [
      for (final (section, titles) in s.sections)
        for (final title in titles) Topic(id: '${s.id}_k${n++}', subjectId: s.id, title: title, section: section),
    ];
  }

  /// Eski konu listesinden (her derste ~15 hazır konu) ana başlık / alt başlık
  /// listesine geçiş. Hiçbir not, fotoğraf, tekrar, kart ya da plan silinmez:
  /// - Kullanıcının hiç dokunmadığı eski hazır konular kaldırılır.
  /// - İçinde bir şey olan, adı değişmiş ya da kullanıcının eklediği konular
  ///   ana başlıksız ("Kendi konuların") olarak dersin içinde kalır; adı bir alt
  ///   başlıkla aynıysa o alt başlığın yerine geçer.
  /// - Eksik dersler (Histoloji ve Embriyoloji) eklenir.
  void migrateCurriculum() {
    final usedIds = <String>{
      for (final c in flashcards) c.topicId,
      for (final p in plans)
        if (p.topicId != null) p.topicId!,
    };
    String norm(String x) => x.trim().toLowerCase();

    for (var si = 0; si < tusSeed.length; si++) {
      final seed = tusSeed[si];
      var sub = subject(seed.id);
      if (sub == null) {
        sub = Subject(id: seed.id, name: seed.name, group: seed.group, color: seed.color);
        // Hazır sıradaki bir önceki dersin hemen arkasına koy.
        var at = subjects.length;
        for (var k = si - 1; k >= 0; k--) {
          final i = subjects.indexWhere((x) => x.id == tusSeed[k].id);
          if (i >= 0) {
            at = i + 1;
            break;
          }
        }
        subjects.insert(at, sub);
      }
      final legacy = legacySeedTopics[seed.id] ?? const <String>[];
      bool untouchedDefault(Topic t) {
        final m = RegExp('^${RegExp.escape(seed.id)}_(\\d+)\$').firstMatch(t.id);
        if (m == null) return false;
        final i = int.parse(m.group(1)!);
        return i < legacy.length &&
            legacy[i] == t.title &&
            t.section == null &&
            t.entries.isEmpty &&
            t.reviews.isEmpty &&
            t.level == 0 &&
            !t.starred &&
            !usedIds.contains(t.id);
      }

      final kept = sub.topics.where((t) => !untouchedDefault(t)).toList();
      final ids = {for (final t in kept) t.id};
      final fresh = <Topic>[];
      for (final t in _curriculumTopics(seed)) {
        final same = kept.where((k) => k.section == null && norm(k.title) == norm(t.title)).firstOrNull;
        if (same != null) {
          same.section = t.section;
          kept.remove(same);
          fresh.add(same);
        } else {
          var id = t.id;
          while (ids.contains(id)) {
            id = '${id}x';
          }
          ids.add(id);
          fresh.add(Topic(id: id, subjectId: sub.id, title: t.title, section: t.section));
        }
      }
      sub.topics
        ..clear()
        ..addAll(fresh)
        ..addAll(kept);
    }
    curriculum = curriculumVersion;
  }

  Map<String, dynamic> _toJson() => {
        'version': 2,
        'curriculum': curriculum,
        'subjects': subjects.map((e) => e.toJson()).toList(),
        'plans': plans.map((e) => e.toJson()).toList(),
        'sessions': sessions.map((e) => e.toJson()).toList(),
        'settings': settings.toJson(),
        'timer': timer.toJson(),
        'flashcards': flashcards.map((e) => e.toJson()).toList(),
        'freezes': freezes,
        'frozenDays': frozenDays,
        'lastFreezeAward': lastFreezeAward,
        'extraDays': extraDays.toList(),
        'earnedBadges': earnedBadges,
        'bestStreak': bestStreak,
        'quizLogs': quizLogs.map((e) => e.toJson()).toList(),
        if (pendingPhotoTopic != null) 'pendingPhotoTopic': pendingPhotoTopic,
        if (dailyDay != null) 'dailyDay': dailyDay,
        if (dailyDone.isNotEmpty) 'dailyDone': dailyDone,
      };

  void _fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> list(String k) =>
        ((j[k] as List?) ?? []).map((e) => e as Map<String, dynamic>).toList();
    subjects = list('subjects').map(Subject.fromJson).toList();
    plans = list('plans').map(PlanItem.fromJson).toList();
    sessions = list('sessions').map(Session.fromJson).toList();
    settings = j['settings'] == null ? Settings() : Settings.fromJson(j['settings'] as Map<String, dynamic>);
    timer = j['timer'] == null ? TimerData() : TimerData.fromJson(j['timer'] as Map<String, dynamic>);
    flashcards = list('flashcards').map(Flashcard.fromJson).toList();
    freezes = (j['freezes'] as int?) ?? 1;
    frozenDays = ((j['frozenDays'] as List?) ?? []).cast<String>().toList();
    lastFreezeAward = j['lastFreezeAward'] as String?;
    extraDays = ((j['extraDays'] as List?) ?? []).cast<String>().toSet();
    earnedBadges = ((j['earnedBadges'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, v as String));
    bestStreak = (j['bestStreak'] as int?) ?? 0;
    curriculum = (j['curriculum'] as int?) ?? 1;
    quizLogs = list('quizLogs').map(QuizLog.fromJson).toList();
    pendingPhotoTopic = j['pendingPhotoTopic'] as String?;
    dailyDay = j['dailyDay'] as String?;
    dailyDone = ((j['dailyDone'] as List?) ?? []).cast<String>().toList();
  }

  /// Kayıtlar sıraya girer; yarım yazılmış dosya oluşmasın diye önce geçici dosyaya yazılır.
  Future<void> _save() {
    final data = jsonEncode(_toJson());
    _saving = _saving.then((_) async {
      try {
        final tmp = File('${_file.path}.tmp');
        await tmp.writeAsString(data, flush: true);
        await tmp.rename(_file.path);
      } catch (e) {
        debugPrint('Kaydedilemedi: $e');
      }
    });
    return _saving;
  }

  void _commit({bool reschedule = false}) {
    _checkProgress();
    notifyListeners();
    _save();
    if (reschedule) Notif.scheduleReviews(this);
    onCommit?.call(this);
  }

  void refresh() {
    if (_applyFreezes()) _save();
    notifyListeners();
    onCommit?.call(this);
  }

  // ---------------------------------------------------------------- yedekleme
  /// Tüm defteri (notlar, fotoğraflar, plan, süreler, kartlar) tek bir zip dosyasına yazar.
  /// Dosyanın yolunu ve içindeki fotoğraf sayısını döner.
  Future<(String, int)> exportBackup({Directory? tempDir}) async {
    await _save();
    final tmp = tempDir ?? await getTemporaryDirectory();
    final d = DateTime.now();
    final stamp = '${dayKey(d)}_${d.hour.toString().padLeft(2, '0')}${d.minute.toString().padLeft(2, '0')}';
    final out = '${tmp.path}/TUS-Defterim-yedek-$stamp.zip';
    final photos = await Backup.create(
      dataFile: _file.path,
      images: imagesDir.path,
      outPath: out,
      info: {
        'uygulama': 'TUS Defterim',
        'olusturma': d.toIso8601String(),
        'konu': allTopics.where((t) => t.entries.isNotEmpty).length,
        'fotograf': totalPhotos,
      },
    );
    return (out, photos);
  }

  /// Yedek zip'ini okur ve bu telefondaki verinin yerine koyar. Önce mevcut
  /// veri dosyasının bir kopyası alınır; mevcut fotoğraflar silinmez.
  /// Geri yüklenen not/fotoğraf sayısını döner.
  Future<int> importBackup(String zipPath, {Directory? tempDir}) async {
    final tmp = tempDir ?? await getTemporaryDirectory();
    final work = Directory('${tmp.path}/ice_aktar_${DateTime.now().millisecondsSinceEpoch}');
    try {
      final data = await Backup.extract(zipPath: zipPath, workDir: work.path);
      final map = jsonDecode(data) as Map<String, dynamic>;
      // Önce ayrı bir kopyada dene: dosya bozuksa mevcut veriye hiç dokunulmaz.
      final probe = AppStore();
      try {
        probe._fromJson(map);
        if (probe.subjects.isEmpty) throw const FormatException('Yedekte ders bulunamadı.');
      } finally {
        probe.dispose();
      }

      await _saving;
      if (await _file.exists()) {
        await _file.copy('${_file.path}.ice_aktarma_oncesi_${DateTime.now().millisecondsSinceEpoch}');
      }
      final src = Directory('${work.path}/${Backup.imagesDir}');
      if (await src.exists()) {
        await for (final f in src.list()) {
          if (f is! File) continue;
          final target = File('${imagesDir.path}/${f.uri.pathSegments.last}');
          if (!await target.exists()) await f.copy(target.path);
        }
      }

      final hadTicker = _ticker != null;
      _ticker?.cancel();
      _ticker = null;
      Notif.cancelPomodoro();
      _fromJson(map);
      timer = TimerData();
      pendingPhotoTopic = null;
      newBadges.clear();
      if (curriculum < curriculumVersion) migrateCurriculum();
      _applyFreezes();
      freezeUsedNotice = false;
      _checkProgress(announce: false);
      _commit(reschedule: true);
      if (hadTicker) _ticker = Timer.periodic(const Duration(seconds: 1), _onTick);
      await _saving;
      return allTopics.fold<int>(0, (a, t) => a + t.entries.length);
    } finally {
      try {
        if (await work.exists()) await work.delete(recursive: true);
      } catch (_) {}
    }
  }

  // ---------------------------------------------------------------- seri ve rozetler
  Set<String> _activeDays() => {
        for (final x in sessions) dayKey(x.start),
        for (final t in allTopics)
          for (final r in t.reviews) dayKey(r),
        for (final q in quizLogs) dayKey(q.date),
        ...extraDays,
        ...frozenDays,
      };

  /// Dün boş geçtiyse ve önceki gün çalışıldıysa bir dondurma hakkı kullanır.
  bool _applyFreezes() {
    final active = _activeDays();
    final now = DateTime.now();
    final y = dayKey(DateTime(now.year, now.month, now.day - 1));
    final y2 = dayKey(DateTime(now.year, now.month, now.day - 2));
    if (!active.contains(y) && active.contains(y2) && freezes > 0) {
      frozenDays.add(y);
      freezes--;
      freezeUsedNotice = true;
      return true;
    }
    return false;
  }

  int get totalReviews => allTopics.fold<int>(0, (a, t) => a + t.reviewCount);
  int get totalPhotos => allTopics.fold<int>(0, (a, t) => a + t.photoCount);
  int get totalSeconds => sessions.fold<int>(0, (a, x) => a + x.seconds);
  int get totalCardReviews => flashcards.fold<int>(0, (a, c) => a + c.reviews);

  void _checkProgress({bool announce = true}) {
    final st = streak;
    if (st > bestStreak) bestStreak = st;
    final today = dayKey(DateTime.now());
    // Her 7 günlük seride bir dondurma hakkı (en fazla 2)
    if (st > 0 && st % 7 == 0 && lastFreezeAward != today && freezes < 2) {
      freezes++;
      lastFreezeAward = today;
    }
    final conds = <String, bool>{
      'seri7': bestStreak >= 7,
      'seri30': bestStreak >= 30,
      'seri100': bestStreak >= 100,
      'tekrar100': totalReviews >= 100,
      'tekrar500': totalReviews >= 500,
      'tumdersler': subjects.isNotEmpty && subjects.every((s) => s.topics.any((t) => t.reviewCount > 0)),
      'saat100': totalSeconds >= 100 * 3600,
      'saat500': totalSeconds >= 500 * 3600,
      'kart100': totalCardReviews >= 100,
      'arsiv50': totalPhotos >= 50,
    };
    conds.forEach((id, ok) {
      if (ok && !earnedBadges.containsKey(id)) {
        earnedBadges[id] = DateTime.now().toIso8601String();
        if (announce) newBadges.add(id);
      }
    });
  }

  // ---------------------------------------------------------------- bilgi kartları
  List<Flashcard> cardsFor(String topicId) => flashcards.where((c) => c.topicId == topicId).toList();

  List<Flashcard> dueCards() => flashcards.where((c) => c.isDue).toList();

  void addCard(Flashcard c) {
    flashcards.add(c);
    _commit();
  }

  void updateCard(Flashcard c, {required String front, required String back}) {
    c.front = front;
    c.back = back;
    _commit();
  }

  void deleteCard(Flashcard c) {
    flashcards.remove(c);
    _commit();
  }

  void rateCard(Flashcard c, int result) {
    c.rate(result);
    extraDays.add(dayKey(DateTime.now()));
    _commit();
  }

  Entry? entryById(String? id) {
    if (id == null) return null;
    for (final t in allTopics) {
      for (final e in t.entries) {
        if (e.id == id) return e;
      }
    }
    return null;
  }

  // ---------------------------------------------------------------- sorgular
  Iterable<Topic> get allTopics => subjects.expand((s) => s.topics);

  Subject? subject(String? id) {
    for (final s in subjects) {
      if (s.id == id) return s;
    }
    return null;
  }

  Topic? topic(String? id) {
    if (id == null) return null;
    for (final t in allTopics) {
      if (t.id == id) return t;
    }
    return null;
  }

  File imageFile(Entry e) => File('${imagesDir.path}/${e.image}');

  /// Aralıklı tekrar takvimine göre bugün (veya daha önce) tekrar zamanı gelenler.
  List<Topic> dueTopics() {
    final list = allTopics.where((t) => t.isDue).toList();
    list.sort((a, b) => a.nextDue!.compareTo(b.nextDue!));
    return list;
  }

  /// Ayarlardaki gün sayısından uzun süredir tekrar edilmeyen (içeriği olan) konular.
  List<Topic> staleTopics() {
    final list = allTopics.where((t) => (t.daysSince ?? -1) >= settings.staleDays).toList();
    list.sort((a, b) => b.daysSince!.compareTo(a.daysSince!));
    return list;
  }

  int? get daysToExam {
    final e = settings.examDate;
    if (e == null) return null;
    final d = daysBetween(DateTime.now(), DateTime.parse(e));
    return d < 0 ? null : d;
  }

  // ---------------------------------------------------------------- konular
  void addTopic(Subject s, String title, {String? section}) {
    final t = Topic(id: newId(), subjectId: s.id, title: title, section: section);
    // Ana başlığı verildiyse o başlığın son konusunun arkasına ekle.
    final last = section == null ? -1 : s.topics.lastIndexWhere((x) => x.section == section);
    if (last >= 0) {
      s.topics.insert(last + 1, t);
    } else {
      s.topics.add(t);
    }
    _commit();
  }

  void renameTopic(Topic t, String title) {
    t.title = title;
    for (final p in plans) {
      if (p.topicId == t.id && p.title.isEmpty) p.title = title;
    }
    _commit();
  }

  void deleteTopic(Topic t) {
    for (final e in t.entries) {
      _deleteImage(e);
    }
    for (final p in plans) {
      if (p.topicId == t.id) p.topicId = null;
    }
    subject(t.subjectId)?.topics.remove(t);
    flashcards.removeWhere((c) => c.topicId == t.id);
    _commit(reschedule: true);
  }

  void toggleStar(Topic t) {
    t.starred = !t.starred;
    _commit();
  }

  void setLevel(Topic t, int level) {
    t.level = level;
    _commit();
  }

  /// Bugün zaten tekrar edildiyse tekrar saymaz. Geri alma için true döner.
  bool markReviewed(Topic t) {
    if (t.reviewedToday) return false;
    final now = DateTime.now();
    t.reviews.add(now);
    // Bugünün planındaki bu konuya bağlı görevi otomatik tamamla
    for (final p in plans) {
      if (p.topicId == t.id && p.date == dayKey(now)) p.done = true;
    }
    _commit(reschedule: true);
    return true;
  }

  void undoReview(Topic t) {
    if (t.reviews.isNotEmpty) t.reviews.removeLast();
    _commit(reschedule: true);
  }

  // ---------------------------------------------------------------- notlar ve fotoğraflar
  void addText(Topic t, String text) {
    t.entries.add(Entry(id: newId(), type: 'text', text: text));
    _commit(reschedule: true);
  }

  void updateEntryText(Entry e, String text) {
    e.text = text;
    _commit();
  }

  Future<void> addPhotos(Topic t, List<XFile> files) async {
    for (final f in files) {
      final name = '${newId()}${_ext(f.path)}';
      await File(f.path).copy('${imagesDir.path}/$name');
      t.entries.add(Entry(id: newId(), type: 'photo', image: name));
    }
    _commit(reschedule: true);
  }

  /// Kamera ya da galeri açılmadan önce çağrılır: Android uygulamayı bu sırada
  /// kapatırsa fotoğraf açılışta bu konuya eklenir.
  void setPendingPhotoTopic(String? id) {
    if (pendingPhotoTopic == id) return;
    pendingPhotoTopic = id;
    _save();
  }

  /// Android'de kamera açıkken kapanan uygulamanın kaybolan fotoğraflarını
  /// geri alır. Eklenen fotoğraf sayısını döner.
  Future<int> recoverLostPhotos() async {
    final id = pendingPhotoTopic;
    if (id == null) return 0;
    var n = 0;
    try {
      if (Platform.isAndroid) {
        final r = await ImagePicker().retrieveLostData();
        final files = r.files ?? const <XFile>[];
        final t = topic(id);
        if (!r.isEmpty && files.isNotEmpty && t != null) {
          await addPhotos(t, files);
          n = files.length;
        }
      }
    } catch (e) {
      debugPrint('Kaybolan fotoğraflar alınamadı: $e');
    }
    setPendingPhotoTopic(null);
    return n;
  }

  /// Paylaşımdan gelen fotoğrafı deftere ekler.
  Future<void> addPhotoBytes(Topic t, Uint8List bytes, {String ext = '.jpg', String caption = ''}) async {
    final name = '${newId()}$ext';
    await File('${imagesDir.path}/$name').writeAsBytes(bytes, flush: true);
    t.entries.add(Entry(id: newId(), type: 'photo', image: name, text: caption));
    _commit(reschedule: true);
  }

  /// Dersteki aynı adlı konuyu bulur, yoksa oluşturur.
  Topic findOrCreateTopic(String subjectId, String title) {
    final sub = subject(subjectId) ?? subjects.last;
    final want = title.trim().toLowerCase();
    for (final t in sub.topics) {
      if (t.title.trim().toLowerCase() == want) return t;
    }
    final t = Topic(id: newId(), subjectId: sub.id, title: title.trim().isEmpty ? 'Kaydedilenler' : title.trim());
    sub.topics.add(t);
    _commit();
    return t;
  }

  void togglePrivate(Entry e) {
    e.private = !e.private;
    _commit();
  }

  void deleteEntry(Topic t, Entry e) {
    _deleteImage(e);
    for (final c in flashcards) {
      if (c.imageEntryId == e.id) c.imageEntryId = null;
    }
    t.entries.remove(e);
    _commit();
  }

  void moveEntry(Topic t, Entry e, int delta) {
    final i = t.entries.indexOf(e);
    final j = i + delta;
    if (i < 0 || j < 0 || j >= t.entries.length) return;
    t.entries
      ..removeAt(i)
      ..insert(j, e);
    _commit();
  }

  String _ext(String p) {
    final i = p.lastIndexOf('.');
    if (i < 0 || p.length - i > 6) return '.jpg';
    return p.substring(i).toLowerCase();
  }

  void _deleteImage(Entry e) {
    if (!e.isPhoto || e.image == null) return;
    try {
      final f = imageFile(e);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  // ---------------------------------------------------------------- günlük plan
  List<PlanItem> plansFor(String key) => plans.where((p) => p.date == key).toList();

  List<PlanItem> overduePlans(String key) => plans.where((p) => !p.done && p.date.compareTo(key) < 0).toList();

  void addPlan(PlanItem p) {
    plans.add(p);
    _commit();
  }

  void togglePlan(PlanItem p) {
    p.done = !p.done;
    _commit();
  }

  void deletePlan(PlanItem p) {
    plans.remove(p);
    _commit();
  }

  void carryOver(String key) {
    for (final p in overduePlans(key)) {
      p.date = key;
    }
    _commit();
  }

  int addDueToPlan(String key) {
    final existing = plansFor(key).map((p) => p.topicId).toSet();
    var n = 0;
    for (final t in dueTopics()) {
      if (existing.contains(t.id)) continue;
      plans.add(PlanItem(id: newId(), date: key, title: t.title, subjectId: t.subjectId, topicId: t.id));
      n++;
    }
    _commit();
    return n;
  }

  // ---------------------------------------------------------------- çalışma süresi
  bool get _counting => !timer.pomodoro || timer.phase == 'work';

  int get timerElapsed =>
      timer.accumulated +
      (timer.running && timer.startedAt != null ? DateTime.now().difference(timer.startedAt!).inSeconds : 0);

  bool get timerIdle => !timer.running && timer.accumulated == 0;

  int get pomodoroTarget => (timer.phase == 'work' ? settings.pomodoroMin : settings.breakMin) * 60;

  void _onTick(Timer _) {
    if (!timer.running) return;
    if (timer.pomodoro && timerElapsed >= pomodoroTarget) {
      _completePhase();
      return;
    }
    tick.value++;
  }

  void setPomodoro(bool v) {
    if (!timerIdle) return;
    timer.pomodoro = v;
    timer.phase = 'work';
    _commit();
  }

  void setTimerSubject(String? id) {
    timer.subjectId = id;
    _commit();
  }

  void timerStart() {
    if (timer.running) return;
    timer.running = true;
    timer.startedAt = DateTime.now();
    if (timer.pomodoro) {
      final left = pomodoroTarget - timer.accumulated;
      final work = timer.phase == 'work';
      Notif.schedulePomodoro(
        DateTime.now().add(Duration(seconds: left)),
        work ? 'Odak süresi bitti 🎯' : 'Mola bitti ⏰',
        work ? '${settings.breakMin} dakika mola ver, sonra devam.' : 'Yeni bir odak turuna başlayabilirsin.',
      );
    }
    _commit();
  }

  void timerPause() {
    if (!timer.running) return;
    timer.accumulated = timerElapsed;
    timer.running = false;
    timer.startedAt = null;
    Notif.cancelPomodoro();
    _commit();
  }

  /// Süreyi kaydeder ve sıfırlar. Kaydedilen saniyeyi döner (kaydedilmediyse 0).
  int timerFinish() {
    final sec = timerElapsed;
    var saved = 0;
    if (_counting && sec >= 10) {
      _addSession(sec, timer.subjectId);
      saved = sec;
    }
    _resetTimer();
    timer.phase = 'work';
    _commit();
    return saved;
  }

  void timerReset() {
    _resetTimer();
    timer.phase = 'work';
    _commit();
  }

  void _resetTimer() {
    timer.running = false;
    timer.startedAt = null;
    timer.accumulated = 0;
    Notif.cancelPomodoro();
  }

  void _completePhase() {
    if (timer.phase == 'work') {
      // Uygulama kapalıyken bittiyse oturumu gerçekte çalışılan saate yaz.
      final began = timer.startedAt?.subtract(Duration(seconds: timer.accumulated));
      _addSession(pomodoroTarget, timer.subjectId, start: began);
      timer.phase = 'break';
    } else {
      timer.phase = 'work';
    }
    timer.running = false;
    timer.startedAt = null;
    timer.accumulated = 0;
    tick.value++;
    _commit();
  }

  @visibleForTesting
  void completePhaseForTest() => _completePhase();

  /// Sıradaki tüm kayıtlar diske yazılınca tamamlanır.
  Future<void> flush() => _saving;

  void _addSession(int sec, String? subjectId, {DateTime? start}) {
    sessions.add(Session(
      id: newId(),
      start: start ?? DateTime.now().subtract(Duration(seconds: sec)),
      seconds: sec,
      subjectId: subjectId,
    ));
  }

  void addManualSession(int minutes, String? subjectId) {
    _addSession(minutes * 60, subjectId);
    _commit();
  }

  void deleteSession(Session s) {
    sessions.remove(s);
    _commit();
  }

  void restoreSession(Session s) {
    if (!sessions.contains(s)) sessions.add(s);
    _commit();
  }

  // ---------------------------------------------------------------- soru ve deneme
  void addQuiz(QuizLog q) {
    quizLogs.add(q);
    _commit();
  }

  /// Bir kaydı (aynı kimlikle) günceller.
  void updateQuiz(QuizLog q) {
    final i = quizLogs.indexWhere((x) => x.id == q.id);
    if (i < 0) {
      quizLogs.add(q);
    } else {
      quizLogs[i] = q;
    }
    _commit();
  }

  QuizLog? quizById(String id) {
    for (final q in quizLogs) {
      if (q.id == id) return q;
    }
    return null;
  }

  /// Son [n] ders ders girilmiş denemede her dersin ortalama net oranı (net / soru).
  Map<String, double> examSubjectRates({int n = 5}) {
    final exams = quizLogs.where((q) => q.isExam && q.subjects.isNotEmpty).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final sum = <String, (double, int)>{};
    for (final q in exams.take(n)) {
      for (final x in q.subjects) {
        if (x.total == 0) continue;
        final v = sum[x.subjectId] ?? (0.0, 0);
        sum[x.subjectId] = (v.$1 + x.net, v.$2 + x.total);
      }
    }
    return {for (final e in sum.entries) e.key: e.value.$1 / e.value.$2};
  }

  /// Bir denemenin tekrar listesindeki konuları bugünün planına ekler; eklenen sayıyı döner.
  int addExamReviewToPlan(QuizLog q) {
    final key = dayKey(DateTime.now());
    final existing = plansFor(key).map((p) => p.topicId).toSet();
    var n = 0;
    for (final id in q.reviewTopicIds) {
      final t = topic(id);
      if (t == null || existing.contains(id)) continue;
      plans.add(PlanItem(id: newId(), date: key, title: t.title, subjectId: t.subjectId, topicId: t.id));
      n++;
    }
    for (final sid in q.reviewSubjectIds) {
      final sub = subject(sid);
      if (sub == null) continue;
      final title = '${sub.name} tekrarı${q.label.isEmpty ? '' : ' (${q.label})'}';
      if (plansFor(key).any((p) => p.title == title)) continue;
      plans.add(PlanItem(id: newId(), date: key, title: title, subjectId: sid));
      n++;
    }
    _commit();
    return n;
  }

  void deleteQuiz(QuizLog q) {
    quizLogs.remove(q);
    _commit();
  }

  void restoreQuiz(QuizLog q) {
    if (!quizLogs.contains(q)) quizLogs.add(q);
    _commit();
  }

  /// Bir gündeki çözülen soru sayısı (denemeler dahil).
  int questionsOn(DateTime d) {
    final k = dayKey(d);
    return quizLogs.where((q) => dayKey(q.date) == k).fold<int>(0, (a, q) => a + q.total);
  }

  int get totalQuestions => quizLogs.fold<int>(0, (a, q) => a + q.total);

  /// Bir alt başlığa bağlı soru kayıtlarının toplamı: (soru, doğru, yanlış).
  (int, int, int) topicQuestionStats(String topicId) {
    var n = 0, c = 0, w = 0;
    for (final q in quizLogs) {
      if (q.topicId != topicId) continue;
      n += q.total;
      c += q.allCorrect;
      w += q.allWrong;
    }
    return (n, c, w);
  }

  /// Son 60 günde en az 10 soru cevaplanmış ve doğru oranı %60'ın altında kalan
  /// alt başlıklar, en zayıfı önce: (konu, doğru oranı, soru sayısı).
  List<(Topic, double, int)> weakTopicsByQuestions({DateTime? now}) {
    final since = dateOnly(now ?? DateTime.now()).subtract(const Duration(days: 59));
    final m = <String, (int, int, int)>{};
    for (final q in quizLogs) {
      if (q.topicId == null || q.date.isBefore(since)) continue;
      final v = m[q.topicId!] ?? (0, 0, 0);
      m[q.topicId!] = (v.$1 + q.total, v.$2 + q.allCorrect, v.$3 + q.allWrong);
    }
    final out = <(Topic, double, int)>[];
    m.forEach((id, v) {
      final t = topic(id);
      final answered = v.$2 + v.$3;
      if (t == null || answered < 10) return;
      final acc = v.$2 / answered;
      if (acc < 0.6) out.add((t, acc, v.$1));
    });
    out.sort((a, b) => a.$2.compareTo(b.$2));
    return out;
  }

  // ---------------------------------------------------------------- günün soruları
  static const dailyCount = 10;

  /// Bugünün soruları: önce tekrar zamanı gelen kartlar, sonra notlarından ve
  /// açıklamalı fotoğraflarından hatırlama soruları (zayıf, tekrar zamanı gelen
  /// ve uzun süredir bakılmayan konular önce). Gün içinde aynı liste döner.
  List<DailyItem> dailyItems({DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final rnd = math.Random(today.year * 10000 + today.month * 100 + today.day);
    final out = <DailyItem>[];
    final cards = flashcards.where((c) => c.due == null || !dateOnly(c.due!).isAfter(today)).toList()
      ..sort((a, b) => a.id.compareTo(b.id))
      ..shuffle(rnd);
    for (final c in cards.take(dailyCount ~/ 2)) {
      final t = topic(c.topicId);
      if (t != null) out.add(DailyItem('k_${c.id}', t, card: c));
    }
    final pool = <(Topic, Entry, double)>[];
    for (final t in allTopics) {
      final notes = t.entries.where((e) => !e.isPhoto ? e.text.trim().length >= 15 : e.text.trim().isNotEmpty).toList();
      if (notes.isEmpty) continue;
      final e = notes[rnd.nextInt(notes.length)];
      var w = rnd.nextDouble();
      if (t.level == 1) w += 2;
      if (t.isDue) w += 1.5;
      w += math.min((t.daysSince ?? 0) / 14, 2);
      pool.add((t, e, w));
    }
    pool.sort((a, b) => b.$3.compareTo(a.$3));
    for (final (t, e, _) in pool) {
      if (out.length >= dailyCount) break;
      if (out.any((x) => x.topic.id == t.id)) continue;
      out.add(DailyItem('n_${e.id}', t, entry: e));
    }
    for (final c in cards.skip(dailyCount ~/ 2)) {
      if (out.length >= dailyCount) break;
      final t = topic(c.topicId);
      if (t != null) out.add(DailyItem('k_${c.id}', t, card: c));
    }
    return out;
  }

  int dailyDoneCount({DateTime? now}) =>
      dailyDay == dayKey(now ?? DateTime.now()) ? dailyDone.length : 0;

  bool isDailyDone(DailyItem i) => dailyDay == dayKey(DateTime.now()) && dailyDone.contains(i.id);

  /// Günün sorusunu cevapla. Kartlar her zamanki gibi derecelenir. Notta
  /// hatırlanamayan konu "Zayıf" işaretlenir; hatırlanan ve tekrar zamanı gelen
  /// konu tekrar edilmiş sayılır.
  void answerDaily(DailyItem i, bool remembered) {
    final today = dayKey(DateTime.now());
    if (dailyDay != today) {
      dailyDay = today;
      dailyDone = [];
    }
    if (dailyDone.contains(i.id)) return;
    dailyDone.add(i.id);
    extraDays.add(today);
    if (i.card != null) {
      i.card!.rate(remembered ? 2 : 0);
    } else if (!remembered) {
      i.topic.level = 1;
    } else if (i.topic.isDue && !i.topic.reviewedToday) {
      i.topic.reviews.add(DateTime.now());
    }
    _commit(reschedule: true);
  }

  int secondsOn(DateTime d) {
    final k = dayKey(d);
    var sum = 0;
    for (final x in sessions) {
      if (dayKey(x.start) == k) sum += x.seconds;
    }
    if (k == dayKey(DateTime.now()) && _counting) sum += timerElapsed;
    return sum;
  }

  List<Session> sessionsOn(DateTime d) {
    final k = dayKey(d);
    final list = sessions.where((x) => dayKey(x.start) == k).toList();
    list.sort((a, b) => b.start.compareTo(a.start));
    return list;
  }

  Map<String?, int> secondsBySubject() {
    final m = <String?, int>{};
    for (final x in sessions) {
      m[x.subjectId] = (m[x.subjectId] ?? 0) + x.seconds;
    }
    return m;
  }

  /// Arka arkaya çalışılan (süre kaydı ya da tekrar yapılan) gün sayısı.
  int get streak {
    final active = _activeDays();
    if (_counting && timerElapsed > 0) active.add(dayKey(DateTime.now()));
    var d = dateOnly(DateTime.now());
    if (!active.contains(dayKey(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (active.contains(dayKey(d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  // ---------------------------------------------------------------- ayarlar
  void updateSettings(void Function(Settings s) change, {bool reschedule = true}) {
    change(settings);
    _commit(reschedule: reschedule);
  }
}

/// Günün sorularından biri: bir bilgi kartı ya da bir notu hatırlama sorusu.
class DailyItem {
  DailyItem(this.id, this.topic, {this.card, this.entry});
  final String id;
  final Topic topic;
  final Flashcard? card;
  final Entry? entry;
}
