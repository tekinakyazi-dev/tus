// Tasarımı kontrol etmek için her ekranın görüntüsünü üretir.
// Çalıştırma: flutter test screenshots --update-goldens
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:tus_defterim/main.dart';
import 'package:tus_defterim/models.dart';
import 'package:tus_defterim/screens/review_screen.dart';
import 'package:tus_defterim/screens/cards_screen.dart';
import 'package:tus_defterim/social/share_card.dart';
import 'package:tus_defterim/screens/stats_screen.dart';
import 'package:tus_defterim/social/edit_profile_screen.dart';
import 'package:tus_defterim/social/auth_screen.dart';
import 'package:tus_defterim/social/compose_screen.dart';
import 'package:tus_defterim/screens/settings_screen.dart';
import 'package:tus_defterim/screens/topic_detail_screen.dart';
import 'package:tus_defterim/screens/topics_screen.dart';
import 'package:tus_defterim/social/social_service.dart';
import 'package:tus_defterim/social/leaderboard_screen.dart';
import 'package:tus_defterim/social/notifications_screen.dart';
import 'package:tus_defterim/social/post_detail_screen.dart';
import 'package:tus_defterim/social/profile_screen.dart';

import 'demo_social.dart';
import 'package:tus_defterim/store.dart';
import 'package:tus_defterim/theme.dart';

late AppStore store;

Future<void> _loadFonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final f in manifest) {
    final m = f as Map<String, dynamic>;
    final loader = FontLoader(m['family'] as String);
    for (final font in m['fonts'] as List<dynamic>) {
      loader.addFont(rootBundle.load((font as Map<String, dynamic>)['asset'] as String));
    }
    await loader.load();
  }
}

Topic _t(Subject sub, String title) => sub.topics.firstWhere((t) => t.title == title);

void _seedDemo(AppStore s) {
  final now = DateTime.now();
  DateTime ago(int d, [int h = 10]) => DateTime(now.year, now.month, now.day - d, h);

  s.settings.examDate = dayKey(DateTime(now.year, now.month, now.day + 128));
  s.settings.dailyGoalMin = 360;

  final bio = s.subject('biyokimya')!;
  _t(bio, 'B12 vitamini (Kobalamin)')
    ..reviews.addAll([ago(20), ago(12), ago(3)])
    ..level = 2
    ..starred = true
    ..entries.addAll([
      Entry(id: 'n1', type: 'text', text: 'Yağda eriyen vitaminler: A, D, E, K\nB12 eksikliği → megaloblastik anemi + nörolojik bulgular', createdAt: ago(20)),
      Entry(id: 'n2', type: 'text', text: 'Biotin: karboksilasyon reaksiyonlarının koenzimi (piruvat karboksilaz, asetil-KoA karboksilaz).', createdAt: ago(19)),
    ]);
  _t(bio, 'Glikojen depo hastalıkları')
    ..reviews.addAll([ago(9)])
    ..level = 1
    ..entries.add(Entry(id: 'n3', type: 'text', text: 'Glikojen depo hastalıkları tablosu', createdAt: ago(9)));
  _t(bio, 'Lizozom')
    ..reviews.addAll([ago(14), ago(5)])
    ..level = 3;
  _t(bio, 'Zar transport mekanizmaları').reviews.add(ago(1));
  _t(bio, 'Pürin sentezi ve yıkımı').entries.add(Entry(id: 'n4', type: 'text', text: 'Pürin sentezi', createdAt: ago(16)));

  for (final id in ['anatomi', 'fizyoloji', 'patoloji', 'farmakoloji', 'dahiliye', 'pediatri']) {
    final sub = s.subject(id)!;
    for (var i = 0; i < sub.topics.length; i += (id.length % 3) + 2) {
      sub.topics[i].reviews.add(ago(i + 1));
      sub.topics[i].level = i % 4 == 0 ? 1 : 2;
    }
  }

  final hours = [4.5, 6.2, 3.1, 7.0, 5.4, 6.6, 2.2];
  final subs = ['biyokimya', 'patoloji', 'farmakoloji', 'dahiliye', 'mikrobiyoloji', 'fizyoloji', 'biyokimya'];
  for (var d = 0; d < 7; d++) {
    final sec = (hours[d] * 3600).round();
    s.sessions.add(Session(id: 's$d', start: ago(6 - d, 9), seconds: sec ~/ 2, subjectId: subs[d]));
    s.sessions.add(Session(id: 't$d', start: ago(6 - d, 15), seconds: sec - sec ~/ 2, subjectId: subs[(d + 2) % 7]));
  }

  final k = dayKey(now);
  s.plans.addAll([
    PlanItem(id: 'p1', date: k, title: 'B12 tekrar', subjectId: 'biyokimya', topicId: _t(bio, 'B12 vitamini (Kobalamin)').id, done: true),
    PlanItem(id: 'p2', date: k, title: '100 soru · Patoloji', subjectId: 'patoloji', minutes: 120),
    PlanItem(id: 'p3', date: k, title: 'Deneme analizi', minutes: 45),
    PlanItem(id: 'p4', date: k, title: 'Kardiyoloji video', subjectId: 'dahiliye', minutes: 90),
  ]);
  s.timer.subjectId = 'biyokimya';
  s.earnedBadges.addAll({'seri7': now.toIso8601String(), 'tekrar100': now.toIso8601String()});
  final vt = _t(bio, 'B12 vitamini (Kobalamin)').id;
  s.flashcards.addAll([
    Flashcard(id: 'f1', topicId: vt, front: 'Metilmalonik asit artar, homosistein artar. Hangi vitamin eksik?', back: 'B12 (kobalamin)\nFolat eksikliğinde metilmalonik asit normaldir.'),
    Flashcard(id: 'f2', topicId: vt, front: 'Pellegranın 3 D\'si nedir?', back: 'Dermatit, diyare, demans (B3 / niasin eksikliği)'),
    Flashcard(id: 'f3', topicId: vt, front: 'Transketolazın kofaktörü?', back: 'Tiamin pirofosfat (B1)'),
    Flashcard(id: 'f4', topicId: vt, front: 'Prolil hidroksilaz hangi vitamini ister?', back: 'C vitamini (askorbat)'),
  ]);
}

final guest = SocialService();
late DemoSocial demo;

Widget _app(Widget home, ThemeMode mode, SocialService social) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: store),
        ChangeNotifierProvider<SocialService>.value(value: social),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: mode,
        locale: const Locale('tr'),
        supportedLocales: const [Locale('tr')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: home,
      ),
    );

Future<void> _shoot(WidgetTester t, String name, Widget home,
    {ThemeMode mode = ThemeMode.light, bool signedIn = true}) async {
  t.view.physicalSize = const Size(1170, 2532);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(home, mode, signedIn ? demo : guest));
  await t.pump(const Duration(milliseconds: 300));
  await t.pump(const Duration(milliseconds: 300));
  // Fotoğrafların gerçekten yüklenmesini bekle
  final images = find.byType(Image).evaluate().where((el) {
    final img = (el.widget as Image).image;
    return img is FileImage || img is ResizeImage || img is AssetImage;
  }).toList();
  if (images.isNotEmpty) {
    var done = 0;
    await t.runAsync(() async {
      // Sahte saat bölgesinde başlayan yüklemeler bitmez: önbelleği boşalt, gerçek zamanda yükle
      imageCache.clear();
      imageCache.clearLiveImages();
      await Future.any([
        Future.wait([
          for (final el in images) precacheImage((el.widget as Image).image, el).then((_) => done++),
        ]),
        Future<void>.delayed(const Duration(seconds: 20)),
      ]);
    });
    // ignore: avoid_print
    print('$name: ${images.length} görsel, $done yüklendi');
    // Ağacı yeniden kur ki Image'lar önbellekteki hazır görselleri alsın
    await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: _app(home, mode, signedIn ? demo : guest)));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
  }
  await t.pump(const Duration(milliseconds: 300));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Intl.defaultLocale = 'tr';
    await initializeDateFormatting('tr');
    await _loadFonts();
    final dir = await Directory.systemTemp.createTemp('tus_ss');
    store = AppStore();
    await store.load(dir: dir, ticker: false);
    _seedDemo(store);
    final demoDir = '${Directory.current.path}/screenshots/demo';
    demo = DemoSocial(demoDir);
    await File('$demoDir/vitaminler.png').copy('${store.imagesDir.path}/vit.png');
    await File('$demoDir/lizozomal.png').copy('${store.imagesDir.path}/liz.png');
    final bio = store.subject('biyokimya')!;
    _t(bio, 'B12 vitamini (Kobalamin)').entries.insert(0, Entry(id: 'ph1', type: 'photo', image: 'vit.png', text: 'Kendi özet tablom'));
    _t(bio, 'Lizozom').entries.add(Entry(id: 'ph2', type: 'photo', image: 'liz.png', private: true));
  });

  testWidgets('01 ana sayfa', (t) => _shoot(t, '01_ana_sayfa', const HomeShell()));
  testWidgets('02 ana sayfa koyu', (t) => _shoot(t, '02_ana_sayfa_koyu', const HomeShell(), mode: ThemeMode.dark));
  testWidgets('03 konular', (t) => _shoot(t, '03_konular', const TopicsScreen(subjectId: 'biyokimya')));
  testWidgets('04 konu', (t) => _shoot(t, '04_konu', TopicDetailScreen(topicId: _t(store.subject('biyokimya')!, 'B12 vitamini (Kobalamin)').id)));
  testWidgets('05 bos konu', (t) => _shoot(t, '05_bos_konu', TopicDetailScreen(topicId: store.subject('anatomi')!.topics[1].id)));
  testWidgets('06 plan', (t) => _shoot(t, '06_plan', const HomeShell(initialTab: 1)));
  testWidgets('07 odak', (t) async {
    store.timer
      ..pomodoro = true
      ..phase = 'work'
      ..running = true
      ..accumulated = 0
      ..startedAt = DateTime.now().subtract(const Duration(minutes: 31, seconds: 48));
    await _shoot(t, '07_odak', const HomeShell(initialTab: 2));
    store.timer
      ..running = false
      ..startedAt = null
      ..pomodoro = false;
  });
  testWidgets('08 odak koyu', (t) => _shoot(t, '08_odak_koyu', const HomeShell(initialTab: 2), mode: ThemeMode.dark));
  testWidgets('09 istatistik', (t) => _shoot(t, '09_istatistik', const StatsScreen(standalone: true)));
  testWidgets('10 tekrar', (t) => _shoot(t, '10_tekrar', const ReviewScreen()));
  testWidgets('11 ayarlar', (t) => _shoot(t, '11_ayarlar', const SettingsScreen()));
  testWidgets('12 topluluk', (t) => _shoot(t, '12_topluluk', const HomeShell(initialTab: 4)));
  testWidgets('13 gelisim', (t) => _shoot(t, '13_gelisim', const HomeShell(initialTab: 3)));
  testWidgets('14 giris', (t) => _shoot(t, '14_giris', const AuthScreen(startWithSignUp: true), signedIn: false));
  testWidgets('15 paylas', (t) => _shoot(t, '15_paylas', ComposeScreen(topic: _t(store.subject('biyokimya')!, 'B12 vitamini (Kobalamin)'))));
  testWidgets('16 akis girissiz', (t) => _shoot(t, '16_topluluk_girissiz', const HomeShell(initialTab: 4), signedIn: false));
  testWidgets('17 bildirimler', (t) => _shoot(t, '17_bildirimler', const NotificationsScreen()));
  testWidgets('18 siralama', (t) => _shoot(t, '18_siralama', const LeaderboardScreen()));
  testWidgets('19 gizli profil', (t) => _shoot(t, '19_gizli_profil', const UserProfileScreen(userId: 'ahmet')));
  testWidgets('20 yorumlar', (t) async {
    final post = (await demo.feed('following')).first;
    await _shoot(t, '20_yorumlar', PostDetailScreen(post: post));
  });
  testWidgets('22 kartlar', (t) => _shoot(t, '22_kartlar', CardStudyScreen(cards: [store.flashcards.first], title: 'Vitaminler')));
  testWidgets('23 paylasim karti', (t) => _shoot(t, '23_paylasim_karti', const ShareCardScreen(rankText: 'Selçuk Tıp liginde 2. sıradayım')));
  testWidgets('24 fakulte ligi', (t) => _shoot(t, '24_fakulte_ligi', const LeaderboardScreen(initialTab: 1)));
  testWidgets('25 fakulteler', (t) => _shoot(t, '25_fakulteler', const LeaderboardScreen(initialTab: 2)));
  testWidgets('26 fakulte sec', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(const EditProfileScreen(), ThemeMode.light, demo));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Selçuk Üniversitesi'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    await t.enterText(find.byType(TextField).last, 'konya');
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/26_fakulte_sec.png'));
  });
  testWidgets('21 akis koyu', (t) => _shoot(t, '21_akis_koyu', const HomeShell(initialTab: 1), mode: ThemeMode.dark));
}
