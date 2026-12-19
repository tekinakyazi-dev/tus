int _idCounter = 0;
String newId() => '${DateTime.now().microsecondsSinceEpoch}${_idCounter++}';

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// İki tarih arasındaki takvim günü farkı (saatleri yok sayar).
int daysBetween(DateTime from, DateTime to) =>
    (dateOnly(to).difference(dateOnly(from)).inHours / 24).round();

int _clampInt(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

/// Bir konunun altındaki tek kayıt: yazılı not ya da fotoğraf.
class Entry {
  final String id;
  final String type; // 'text' | 'photo'
  String text; // not metni ya da fotoğraf açıklaması
  final String? image; // uygulama klasöründeki dosya adı
  final DateTime createdAt;
  bool private; // true: "sadece bende kalsın", paylaşım ekranında görünmez

  Entry({required this.id, required this.type, this.text = '', this.image, DateTime? createdAt, this.private = false})
      : createdAt = createdAt ?? DateTime.now();

  bool get isPhoto => type == 'photo';

  Map<String, dynamic> toJson() =>
      {'id': id, 'type': type, 'text': text, 'image': image, 'createdAt': createdAt.toIso8601String(), 'private': private};

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        id: j['id'] as String,
        type: j['type'] as String,
        text: (j['text'] as String?) ?? '',
        image: j['image'] as String?,
        createdAt: DateTime.parse(j['createdAt'] as String),
        private: (j['private'] as bool?) ?? false,
      );
}

class Topic {
  final String id;
  final String subjectId;
  String title;
  String? section; // ana başlık (Excel listesi); null: kullanıcının kendi konusu
  final List<Entry> entries;
  final List<DateTime> reviews; // tekrar geçmişi
  int level; // 0 belirsiz, 1 zayıf, 2 orta, 3 iyi
  bool starred;

  Topic({
    required this.id,
    required this.subjectId,
    required this.title,
    this.section,
    List<Entry>? entries,
    List<DateTime>? reviews,
    this.level = 0,
    this.starred = false,
  })  : entries = entries ?? [],
        reviews = reviews ?? [];

  DateTime? get lastReviewed => reviews.isEmpty ? null : reviews.last;
  int get reviewCount => reviews.length;
  int get photoCount => entries.where((e) => e.isPhoto).length;
  int get noteCount => entries.length - photoCount;
  bool get reviewedToday => lastReviewed != null && dayKey(lastReviewed!) == dayKey(DateTime.now());

  /// Son tekrar; hiç tekrar yoksa ilk not/fotoğrafın eklendiği an.
  DateTime? get baseline {
    if (reviews.isNotEmpty) return reviews.last;
    if (entries.isEmpty) return null;
    return entries.map((e) => e.createdAt).reduce((a, b) => a.isBefore(b) ? a : b);
  }

  int? get daysSince => baseline == null ? null : daysBetween(baseline!, DateTime.now());

  /// Aralıklı tekrar: her tekrarda aralık uzar. "Zayıf" işaretli konular daha sık,
  /// "İyi" işaretliler daha seyrek gelir.
  static const intervals = [1, 2, 4, 7, 15, 30, 60];

  DateTime? get nextDue {
    final b = baseline;
    if (b == null) return null;
    final last = intervals.length - 1;
    var i = _clampInt(reviewCount, 0, last);
    if (level == 1) i = _clampInt(i - 1, 0, last);
    if (level == 3) i = _clampInt(i + 1, 0, last);
    return dateOnly(b).add(Duration(days: intervals[i]));
  }

  bool get isDue {
    final n = nextDue;
    return n != null && !n.isAfter(dateOnly(DateTime.now()));
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'title': title,
        if (section != null) 'section': section,
        'entries': entries.map((e) => e.toJson()).toList(),
        'reviews': reviews.map((e) => e.toIso8601String()).toList(),
        'level': level,
        'starred': starred,
      };

  factory Topic.fromJson(Map<String, dynamic> j) => Topic(
        id: j['id'] as String,
        subjectId: j['subjectId'] as String,
        title: j['title'] as String,
        section: j['section'] as String?,
        entries: ((j['entries'] as List?) ?? []).map((e) => Entry.fromJson(e as Map<String, dynamic>)).toList(),
        reviews: ((j['reviews'] as List?) ?? []).map((e) => DateTime.parse(e as String)).toList(),
        level: (j['level'] as int?) ?? 0,
        starred: (j['starred'] as bool?) ?? false,
      );
}

class Subject {
  final String id;
  String name;
  final String group; // 'temel' | 'klinik'
  final int color;
  final List<Topic> topics;

  Subject({required this.id, required this.name, required this.group, required this.color, List<Topic>? topics})
      : topics = topics ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'group': group,
        'color': color,
        'topics': topics.map((t) => t.toJson()).toList(),
      };

  factory Subject.fromJson(Map<String, dynamic> j) => Subject(
        id: j['id'] as String,
        name: j['name'] as String,
        group: j['group'] as String,
        color: j['color'] as int,
        topics: ((j['topics'] as List?) ?? []).map((e) => Topic.fromJson(e as Map<String, dynamic>)).toList(),
      );
}

class PlanItem {
  final String id;
  String date; // yyyy-MM-dd
  String title;
  String? subjectId;
  String? topicId;
  int? minutes;
  bool done;

  PlanItem({
    required this.id,
    required this.date,
    required this.title,
    this.subjectId,
    this.topicId,
    this.minutes,
    this.done = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'title': title,
        'subjectId': subjectId,
        'topicId': topicId,
        'minutes': minutes,
        'done': done,
      };

  factory PlanItem.fromJson(Map<String, dynamic> j) => PlanItem(
        id: j['id'] as String,
        date: j['date'] as String,
        title: j['title'] as String,
        subjectId: j['subjectId'] as String?,
        topicId: j['topicId'] as String?,
        minutes: j['minutes'] as int?,
        done: (j['done'] as bool?) ?? false,
      );
}

/// Kronometre/pomodoro ile kaydedilen çalışma süresi.
class Session {
  final String id;
  final DateTime start;
  final int seconds;
  final String? subjectId;

  Session({required this.id, required this.start, required this.seconds, this.subjectId});

  Map<String, dynamic> toJson() =>
      {'id': id, 'start': start.toIso8601String(), 'seconds': seconds, 'subjectId': subjectId};

  factory Session.fromJson(Map<String, dynamic> j) => Session(
        id: j['id'] as String,
        start: DateTime.parse(j['start'] as String),
        seconds: j['seconds'] as int,
        subjectId: j['subjectId'] as String?,
      );
}

class Settings {
  bool notifOn;
  int notifHour;
  int notifMinute;
  int staleDays; // kaç gün tekrar edilmezse "uzun süredir" sayılsın
  int dailyGoalMin;
  int pomodoroMin;
  int breakMin;
  String? examDate; // yyyy-MM-dd
  int themeMode; // 0 sistem, 1 açık, 2 koyu
  String? lastBackup; // son yedeğin alındığı an (ISO)

  Settings({
    this.notifOn = false,
    this.notifHour = 20,
    this.notifMinute = 0,
    this.staleDays = 7,
    this.dailyGoalMin = 360,
    this.pomodoroMin = 50,
    this.breakMin = 10,
    this.examDate,
    this.themeMode = 0,
    this.lastBackup,
  });

  Map<String, dynamic> toJson() => {
        'notifOn': notifOn,
        'notifHour': notifHour,
        'notifMinute': notifMinute,
        'staleDays': staleDays,
        'dailyGoalMin': dailyGoalMin,
        'pomodoroMin': pomodoroMin,
        'breakMin': breakMin,
        'examDate': examDate,
        'themeMode': themeMode,
        'lastBackup': lastBackup,
      };

  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
        notifOn: (j['notifOn'] as bool?) ?? false,
        notifHour: (j['notifHour'] as int?) ?? 20,
        notifMinute: (j['notifMinute'] as int?) ?? 0,
        staleDays: (j['staleDays'] as int?) ?? 7,
        dailyGoalMin: (j['dailyGoalMin'] as int?) ?? 360,
        pomodoroMin: (j['pomodoroMin'] as int?) ?? 50,
        breakMin: (j['breakMin'] as int?) ?? 10,
        examDate: j['examDate'] as String?,
        themeMode: (j['themeMode'] as int?) ?? 0,
        lastBackup: j['lastBackup'] as String?,
      );
}

/// Kronometrenin anlık durumu; uygulama kapansa da kaldığı yerden devam eder.
class TimerData {
  bool running;
  DateTime? startedAt;
  int accumulated; // saniye
  bool pomodoro;
  String phase; // 'work' | 'break'
  String? subjectId;

  TimerData({
    this.running = false,
    this.startedAt,
    this.accumulated = 0,
    this.pomodoro = false,
    this.phase = 'work',
    this.subjectId,
  });

  Map<String, dynamic> toJson() => {
        'running': running,
        'startedAt': startedAt?.toIso8601String(),
        'accumulated': accumulated,
        'pomodoro': pomodoro,
        'phase': phase,
        'subjectId': subjectId,
      };

  factory TimerData.fromJson(Map<String, dynamic> j) => TimerData(
        running: (j['running'] as bool?) ?? false,
        startedAt: j['startedAt'] == null ? null : DateTime.parse(j['startedAt'] as String),
        accumulated: (j['accumulated'] as int?) ?? 0,
        pomodoro: (j['pomodoro'] as bool?) ?? false,
        phase: (j['phase'] as String?) ?? 'work',
        subjectId: j['subjectId'] as String?,
      );
}

/// Kullanıcının kendi notundan hazırladığı soru-cevap kartı.
class Flashcard {
  final String id;
  final String topicId;
  String front;
  String back;
  String? imageEntryId; // cevap olarak gösterilecek fotoğraf
  int box; // 0 yeni, arttıkça aralık uzar
  DateTime? due;
  int reviews;
  final DateTime createdAt;

  Flashcard({
    required this.id,
    required this.topicId,
    required this.front,
    this.back = '',
    this.imageEntryId,
    this.box = 0,
    this.due,
    this.reviews = 0,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  static const intervals = [0, 1, 3, 7, 14, 30, 60];

  bool get isDue => due == null || !dateOnly(due!).isAfter(dateOnly(DateTime.now()));

  /// 0: bilemedim, 1: zor, 2: bildim
  void rate(int result) {
    final last = intervals.length - 1;
    if (result == 0) {
      box = 0;
    } else if (result == 2) {
      box = _clampInt(box + 1, 1, last);
    } else {
      box = _clampInt(box, 1, last);
    }
    final today = dateOnly(DateTime.now());
    due = result == 0 ? today : today.add(Duration(days: result == 1 ? (intervals[box] / 2).ceil() : intervals[box]));
    reviews++;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'topicId': topicId,
        'front': front,
        'back': back,
        'imageEntryId': imageEntryId,
        'box': box,
        'due': due?.toIso8601String(),
        'reviews': reviews,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Flashcard.fromJson(Map<String, dynamic> j) => Flashcard(
        id: j['id'] as String,
        topicId: j['topicId'] as String,
        front: j['front'] as String,
        back: (j['back'] as String?) ?? '',
        imageEntryId: j['imageEntryId'] as String?,
        box: (j['box'] as int?) ?? 0,
        due: j['due'] == null ? null : DateTime.parse(j['due'] as String),
        reviews: (j['reviews'] as int?) ?? 0,
        createdAt: j['createdAt'] == null ? null : DateTime.parse(j['createdAt'] as String),
      );
}

/// Soru çözümü ya da deneme sınavı kaydı.
/// Denemede [split] açıksa doğru/yanlış/boş Temel Tıp Bilimleri testi,
/// clinical* alanları Klinik Tıp Bilimleri testidir.
class QuizLog {
  final String id;
  final DateTime date;
  final String kind; // 'soru' | 'deneme'
  final String? subjectId; // null: karışık / deneme
  final String? topicId; // bağlı alt başlık (isteğe bağlı)
  final String label; // ör. deneme adı ya da kaynak
  final int correct;
  final int wrong;
  final int blank;
  final bool split; // deneme temel/klinik ayrı girildi
  final int clinicalCorrect;
  final int clinicalWrong;
  final int clinicalBlank;
  final double? kScore; // yayının verdiği K puanı
  final double? tScore; // yayının verdiği T puanı
  final List<ExamSubject> subjects; // denemede ders ders sonuçlar (boşsa yalnız toplam girildi)
  final List<String> reviewTopicIds; // bu denemeden tekrar edilecek alt başlıklar
  final List<String> reviewSubjectIds; // bu denemeden tekrar edilecek dersler
  final String note; // denemeyle ilgili kendi notu

  QuizLog({
    required this.id,
    required this.date,
    this.kind = 'soru',
    this.subjectId,
    this.topicId,
    this.label = '',
    this.correct = 0,
    this.wrong = 0,
    this.blank = 0,
    this.split = false,
    this.clinicalCorrect = 0,
    this.clinicalWrong = 0,
    this.clinicalBlank = 0,
    this.kScore,
    this.tScore,
    this.subjects = const [],
    this.reviewTopicIds = const [],
    this.reviewSubjectIds = const [],
    this.note = '',
  });

  /// Ders ders sonuçlardan temel/klinik toplamları hesaplanmış bir deneme kaydı.
  /// [groupOf] bir dersin 'temel' mi 'klinik' mi olduğunu söyler.
  factory QuizLog.exam({
    required String id,
    required DateTime date,
    required List<ExamSubject> subjects,
    required String Function(String subjectId) groupOf,
    String label = '',
    double? kScore,
    double? tScore,
    List<String> reviewTopicIds = const [],
    List<String> reviewSubjectIds = const [],
    String note = '',
  }) {
    var c = 0, w = 0, b = 0, cc = 0, cw = 0, cb = 0;
    for (final x in subjects) {
      if (groupOf(x.subjectId) == 'klinik') {
        cc += x.correct;
        cw += x.wrong;
        cb += x.blank;
      } else {
        c += x.correct;
        w += x.wrong;
        b += x.blank;
      }
    }
    return QuizLog(
      id: id,
      date: date,
      kind: 'deneme',
      label: label,
      correct: c,
      wrong: w,
      blank: b,
      split: true,
      clinicalCorrect: cc,
      clinicalWrong: cw,
      clinicalBlank: cb,
      kScore: kScore,
      tScore: tScore,
      subjects: subjects,
      reviewTopicIds: reviewTopicIds,
      reviewSubjectIds: reviewSubjectIds,
      note: note,
    );
  }

  /// Aynı kaydın tekrar listesi ya da notu değişmiş kopyası.
  QuizLog withReview({List<String>? topics, List<String>? subjectIds, String? note}) => QuizLog(
        id: id,
        date: date,
        kind: kind,
        subjectId: subjectId,
        topicId: topicId,
        label: label,
        correct: correct,
        wrong: wrong,
        blank: blank,
        split: split,
        clinicalCorrect: clinicalCorrect,
        clinicalWrong: clinicalWrong,
        clinicalBlank: clinicalBlank,
        kScore: kScore,
        tScore: tScore,
        subjects: subjects,
        reviewTopicIds: topics ?? reviewTopicIds,
        reviewSubjectIds: subjectIds ?? reviewSubjectIds,
        note: note ?? this.note,
      );

  bool get isExam => kind == 'deneme';
  int get allCorrect => correct + clinicalCorrect;
  int get allWrong => wrong + clinicalWrong;
  int get total => correct + wrong + blank + clinicalCorrect + clinicalWrong + clinicalBlank;

  /// TUS hesabı: 4 yanlış 1 doğruyu götürür.
  double get net => allCorrect - allWrong / 4;
  double get basicNet => correct - wrong / 4;
  double get clinicalNet => clinicalCorrect - clinicalWrong / 4;

  /// Cevaplananlar içinde doğru oranı (0-1).
  double get accuracy => allCorrect + allWrong == 0 ? 0 : allCorrect / (allCorrect + allWrong);

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'kind': kind,
        'subjectId': subjectId,
        if (topicId != null) 'topicId': topicId,
        'label': label,
        'correct': correct,
        'wrong': wrong,
        'blank': blank,
        if (split) 'split': true,
        if (split) 'clinicalCorrect': clinicalCorrect,
        if (split) 'clinicalWrong': clinicalWrong,
        if (split) 'clinicalBlank': clinicalBlank,
        if (kScore != null) 'kScore': kScore,
        if (tScore != null) 'tScore': tScore,
        if (subjects.isNotEmpty) 'subjects': subjects.map((e) => e.toJson()).toList(),
        if (reviewTopicIds.isNotEmpty) 'reviewTopicIds': reviewTopicIds,
        if (reviewSubjectIds.isNotEmpty) 'reviewSubjectIds': reviewSubjectIds,
        if (note.isNotEmpty) 'note': note,
      };

  factory QuizLog.fromJson(Map<String, dynamic> j) => QuizLog(
        id: j['id'] as String,
        date: DateTime.parse(j['date'] as String),
        kind: (j['kind'] as String?) ?? 'soru',
        subjectId: j['subjectId'] as String?,
        topicId: j['topicId'] as String?,
        label: (j['label'] as String?) ?? '',
        correct: (j['correct'] as int?) ?? 0,
        wrong: (j['wrong'] as int?) ?? 0,
        blank: (j['blank'] as int?) ?? 0,
        split: (j['split'] as bool?) ?? false,
        clinicalCorrect: (j['clinicalCorrect'] as int?) ?? 0,
        clinicalWrong: (j['clinicalWrong'] as int?) ?? 0,
        clinicalBlank: (j['clinicalBlank'] as int?) ?? 0,
        kScore: (j['kScore'] as num?)?.toDouble(),
        tScore: (j['tScore'] as num?)?.toDouble(),
        subjects: ((j['subjects'] as List?) ?? [])
            .map((e) => ExamSubject.fromJson(e as Map<String, dynamic>))
            .toList(),
        reviewTopicIds: ((j['reviewTopicIds'] as List?) ?? []).cast<String>().toList(),
        reviewSubjectIds: ((j['reviewSubjectIds'] as List?) ?? []).cast<String>().toList(),
        note: (j['note'] as String?) ?? '',
      );
}

/// Denemede bir dersin sonucu.
class ExamSubject {
  const ExamSubject(this.subjectId, {this.correct = 0, this.wrong = 0, this.blank = 0});
  final String subjectId;
  final int correct, wrong, blank;

  int get total => correct + wrong + blank;
  double get net => correct - wrong / 4;

  /// Sorulan soruya göre net oranı (0-1); soru yoksa null.
  double? get netRate => total == 0 ? null : net / total;

  Map<String, dynamic> toJson() => {'s': subjectId, 'd': correct, 'y': wrong, 'b': blank};

  factory ExamSubject.fromJson(Map<String, dynamic> j) => ExamSubject(
        j['s'] as String,
        correct: (j['d'] as int?) ?? 0,
        wrong: (j['y'] as int?) ?? 0,
        blank: (j['b'] as int?) ?? 0,
      );
}

/// Kullanıcının kendi denemelerinden (yayının verdiği puanı girilmiş olanlar)
/// temel ve klinik netten puana giden doğrusal bir tahmin kurar:
/// puan ≈ a + b·temel net + c·klinik net. ÖSYM puanı her sınavın ortalamasına
/// göre hesapladığı için bu yalnızca kaba bir tahmindir.
class ScoreEstimator {
  ScoreEstimator._(this.a, this.b, this.c, this.samples);
  final double a, b, c;
  final int samples;

  static const minSamples = 4;

  double predict(double basicNet, double clinicalNet) => a + b * basicNet + c * clinicalNet;

  /// [score] K ya da T puanını seçer. Yeterli ve çeşitli veri yoksa null.
  static ScoreEstimator? fit(List<QuizLog> logs, double? Function(QuizLog) score) {
    final pts = [
      for (final q in logs)
        if (q.isExam && q.split && score(q) != null) (q.basicNet, q.clinicalNet, score(q)!),
    ];
    if (pts.length < minSamples) return null;
    // Normal denklemler (3x3), küçük bir sırt cezasıyla (aynı netler tekrar ederse çökmesin).
    final m = List.generate(3, (_) => List.filled(4, 0.0));
    for (final (x1, x2, y) in pts) {
      final v = [1.0, x1, x2];
      for (var i = 0; i < 3; i++) {
        for (var j = 0; j < 3; j++) {
          m[i][j] += v[i] * v[j];
        }
        m[i][3] += v[i] * y;
      }
    }
    m[1][1] += 1e-3;
    m[2][2] += 1e-3;
    for (var col = 0; col < 3; col++) {
      var piv = col;
      for (var r = col + 1; r < 3; r++) {
        if (m[r][col].abs() > m[piv][col].abs()) piv = r;
      }
      if (m[piv][col].abs() < 1e-9) return null;
      final t = m[col];
      m[col] = m[piv];
      m[piv] = t;
      for (var r = 0; r < 3; r++) {
        if (r == col) continue;
        final f = m[r][col] / m[col][col];
        for (var k = col; k < 4; k++) {
          m[r][k] -= f * m[col][k];
        }
      }
    }
    final a = m[0][3] / m[0][0], b = m[1][3] / m[1][1], c = m[2][3] / m[2][2];
    if (!a.isFinite || !b.isFinite || !c.isFinite) return null;
    return ScoreEstimator._(a, b, c, pts.length);
  }
}

/// TUS netini okunaklı yazar (ör. 87,25).
String fmtNet(double v) {
  final s = v.toStringAsFixed(2);
  final t = s.endsWith('.00') ? s.substring(0, s.length - 3) : (s.endsWith('0') ? s.substring(0, s.length - 1) : s);
  return t.replaceAll('.', ',');
}
