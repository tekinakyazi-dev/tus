// Ekran görüntüleri için sunucusuz, sahte verili sosyal servis.
import 'package:tus_defterim/social/social_models.dart';
import 'package:tus_defterim/social/social_service.dart';
import 'package:tus_defterim/social/terms.dart';
import 'package:tus_defterim/store.dart';

class DemoSocial extends SocialService {
  DemoSocial(this.demoDir) {
    me = meProfile;
    unread = 3;
    pendingRequests = 2;
  }

  final String demoDir;

  static const meProfile = Profile(
    id: 'me',
    username: 'zeynep.tus',
    fullName: 'Zeynep Kaya',
    bio: 'Hedef dahiliye. Her gün bir tablo, her hafta bir deneme.',
    school: 'Selçuk Tıp · Dönem 6',
    followers: 128,
    following: 96,
    posts: 24,
    termsVersion: kTermsVersion,
    faculty: 'Selçuk Üniversitesi',
    serverBadges: ['kurucu', 'davetci'],
    streak: 8,
  );

  static const others = <Profile>[
    Profile(id: 'elif', username: 'elif_tus', fullName: 'Elif Demir', school: 'Hacettepe Tıp', followers: 412, following: 180, posts: 61, termsVersion: kTermsVersion),
    Profile(id: 'mert', username: 'mert.dr', fullName: 'Mert Yılmaz', school: 'Ege Tıp', followers: 233, following: 201, posts: 38, termsVersion: kTermsVersion),
    Profile(id: 'ahmet', username: 'ahmet.k', fullName: 'Ahmet Kara', school: 'Ankara Tıp', bio: 'Pediatri yolcusu', followers: 87, following: 90, posts: 12, termsVersion: kTermsVersion),
    Profile(id: 'selin', username: 'selin.md', fullName: 'Selin Aydın', school: 'Selçuk Tıp', followers: 150, following: 141, posts: 19, termsVersion: kTermsVersion),
    Profile(id: 'burak', username: 'burak_tus27', fullName: 'Burak Öz', school: 'Gazi Tıp', followers: 64, following: 70, posts: 7, termsVersion: kTermsVersion),
  ];

  Profile _p(String id) => id == 'me' ? meProfile : others.firstWhere((p) => p.id == id);

  DateTime _ago(int minutes) => DateTime.now().subtract(Duration(minutes: minutes));

  Post _post(String id, String user, String? subject, String topic, String body, List<String> images,
          int likes, int comments, int minutesAgo, bool liked) =>
      Post(
        id: id,
        userId: user,
        username: _p(user).username,
        fullName: _p(user).fullName,
        subjectId: subject,
        topicTitle: topic,
        body: body,
        images: images,
        likeCount: likes,
        commentCount: comments,
        createdAt: _ago(minutesAgo),
        liked: liked,
      );

  List<Post> get _following => [
        _post('p1', 'elif', 'biyokimya', 'Lizozomal Depo Hastalıkları',
            'Sınavdan önce son bakış tablom. Kiraz kırmızısı makula hem Niemann-Pick hem Tay-Sachs\'ta var; ayrım hepatosplenomegali ile.',
            ['$demoDir/lizozomal.png'], 86, 14, 125, true),
        _post('p2', 'mert', 'farmakoloji', 'Otonom Sinir Sistemi İlaçları',
            'Antikolinerjik zehirlenme kodlaması:\nKırmızı (deri) · Sıcak (ateş) · Kuru (sekresyon yok) · Kör (midriyazis) · Deli (ajitasyon)\n\nAntidot: fizostigmin.',
            [], 142, 23, 310, false),
        _post('p3', 'me', 'biyokimya', 'Vitaminler', 'Suda eriyen vitaminler, kendi özetim.',
            ['$demoDir/vitaminler.png'], 57, 8, 1500, false),
      ];

  @override
  String? get uid => 'me';

  @override
  Future<void> refreshMe() async {}

  @override
  Future<void> refreshCounts() async {}

  @override
  Future<void> markAllRead() async {}

  @override
  Future<void> syncStudy(AppStore store) async {}

  @override
  Future<Profile?> profile(String id) async => _p(id);

  @override
  Future<FollowState> followState(String other) async =>
      other == 'me' ? FollowState.self : (other == 'ahmet' ? FollowState.none : FollowState.following);

  @override
  Future<bool> canView(String owner) async => owner != 'ahmet';

  @override
  Future<bool> isBlockedByMe(String other) async => false;

  @override
  Future<void> studyHeartbeat({required bool running, String? subject, DateTime? since}) async {}

  @override
  Future<void> recordSave(String postId) async {}

  @override
  Future<List<String>> faculties() async => ['Selçuk Üniversitesi', 'Hacettepe Üniversitesi'];

  @override
  Future<List<LivePerson>> studyingNow() async => [
        LivePerson(userId: 'elif', username: 'elif_tus', fullName: 'Elif Demir', subject: 'Farmakoloji', since: _ago(34)),
        LivePerson(userId: 'mert', username: 'mert.dr', fullName: 'Mert Yılmaz', subject: 'Dahiliye', since: _ago(12)),
        LivePerson(userId: 'selin', username: 'selin.md', fullName: 'Selin Aydın', subject: 'Patoloji', since: _ago(51)),
      ];

  @override
  Future<List<LeaderRow>> facultyLeaderboard() async => const [
        LeaderRow(userId: 'selin', username: 'selin.md', fullName: 'Selin Aydın', seconds: 52 * 3600),
        LeaderRow(userId: 'me', username: 'zeynep.tus', fullName: 'Zeynep Kaya', seconds: 41 * 3600 + 20 * 60),
        LeaderRow(userId: 'x1', username: 'kaan.tus', fullName: 'Kaan Er', seconds: 39 * 3600 + 10 * 60),
        LeaderRow(userId: 'x2', username: 'ayse_dr', fullName: 'Ayşe Tan', seconds: 33 * 3600),
        LeaderRow(userId: 'x3', username: 'emre.md', fullName: 'Emre Kılıç', seconds: 27 * 3600 + 40 * 60),
        LeaderRow(userId: 'x4', username: 'deniz.tus', fullName: 'Deniz Ak', seconds: 18 * 3600),
      ];

  @override
  Future<List<FacultyRow>> facultyRanking() async => const [
        FacultyRow(faculty: 'Hacettepe Üniversitesi', members: 84, avgSeconds: 31 * 3600),
        FacultyRow(faculty: 'Selçuk Üniversitesi', members: 57, avgSeconds: 29 * 3600 + 30 * 60),
        FacultyRow(faculty: 'Ege Üniversitesi', members: 63, avgSeconds: 27 * 3600),
      ];

  @override
  Future<int> weeklySeconds(String userId) async => 41 * 3600 + 20 * 60;

  @override
  Future<List<Post>> feed(String mode, {DateTime? before, String? userId, int limit = 15}) async {
    if (before != null) return [];
    if (mode == 'user') return _following.where((p) => p.userId == userId).toList();
    return _following;
  }

  @override
  Future<String?> imageUrl(String path) async => null;

  @override
  Future<List<Comment>> comments(String postId) async => [
        Comment(id: 'c1', userId: 'mert', username: 'mert.dr', body: 'Fabry\'yi hep unutuyordum, kaydettim.', createdAt: _ago(100)),
        Comment(id: 'c2', userId: 'selin', username: 'selin.md', body: 'Hunter\'da kornea temiz, Hurler\'da bulanık. Süper ayrım.', createdAt: _ago(70)),
        Comment(id: 'c3', userId: 'me', username: 'zeynep.tus', body: 'Defterime ekledim, teşekkürler!', createdAt: _ago(20)),
      ];

  @override
  Future<List<Profile>> requests() async => [others[3], others[4]];

  @override
  Future<List<AppNotification>> notifications() async => [
        AppNotification(id: 1, type: 'like', actorId: 'elif', actorUsername: 'elif_tus', postId: 'p3', read: false, createdAt: _ago(12)),
        AppNotification(id: 2, type: 'comment', actorId: 'mert', actorUsername: 'mert.dr', postId: 'p3', preview: 'B12 satırı tam ihtiyacım olan şeydi', read: false, createdAt: _ago(45)),
        AppNotification(id: 3, type: 'follow_accepted', actorId: 'elif', actorUsername: 'elif_tus', read: false, createdAt: _ago(180)),
        AppNotification(id: 4, type: 'follow', actorId: 'selin', actorUsername: 'selin.md', read: true, createdAt: _ago(600)),
        AppNotification(id: 5, type: 'like', actorId: 'burak', actorUsername: 'burak_tus27', postId: 'p3', read: true, createdAt: _ago(1440)),
      ];

  @override
  Future<List<LeaderRow>> leaderboard() async => const [
        LeaderRow(userId: 'elif', username: 'elif_tus', fullName: 'Elif Demir', seconds: 48 * 3600 + 30 * 60),
        LeaderRow(userId: 'me', username: 'zeynep.tus', fullName: 'Zeynep Kaya', seconds: 41 * 3600 + 20 * 60),
        LeaderRow(userId: 'mert', username: 'mert.dr', fullName: 'Mert Yılmaz', seconds: 37 * 3600 + 5 * 60),
        LeaderRow(userId: 'selin', username: 'selin.md', fullName: 'Selin Aydın', seconds: 30 * 3600 + 45 * 60),
        LeaderRow(userId: 'burak', username: 'burak_tus27', fullName: 'Burak Öz', seconds: 22 * 3600 + 10 * 60),
        LeaderRow(userId: 'ahmet', username: 'ahmet.k', fullName: 'Ahmet Kara', seconds: 15 * 3600),
      ];
}
