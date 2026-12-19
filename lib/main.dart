import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'dart:async';

import 'badge_widgets.dart';
import 'home_widget_sync.dart';
import 'notifications.dart';
import 'social/feed_screen.dart';
import 'social/profile_screen.dart';
import 'social/social_service.dart';
import 'screens/plan_screen.dart';
import 'screens/subjects_screen.dart';
import 'screens/timer_screen.dart';
import 'screens/topic_detail_screen.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

final navKey = GlobalKey<NavigatorState>();

/// Bildirime dokununca ilgili konuyu açar.
void openTopic(String? id) {
  if (id == null || id.isEmpty) return;
  navKey.currentState?.push(MaterialPageRoute(builder: (_) => TopicDetailScreen(topicId: id)));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Plus Jakarta Sans yazı tipinin lisansı (SIL OFL) lisanslar sayfasında görünsün.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Plus Jakarta Sans'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  Intl.defaultLocale = 'tr';
  await initializeDateFormatting('tr');
  await Notif.init(onTap: openTopic);

  final store = AppStore();
  await store.load();
  AppStore.onCommit = HomeWidgetSync.schedule;
  HomeWidgetSync.update(store);
  Notif.scheduleReviews(store);
  final launchPayload = await Notif.launchPayload();

  final social = SocialService();
  try {
    await SocialService.initialize();
    // Ağ yavaşsa açılış beklemesin: profil ve sayaçlar arka planda gelir.
    unawaited(social.start().then((_) => social.syncStudy(store)).catchError((Object e) {
      debugPrint('Sosyal özellikler başlatılamadı: $e');
    }));
  } catch (e) {
    debugPrint('Sosyal özellikler başlatılamadı: $e');
  }

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: store),
      ChangeNotifierProvider.value(value: social),
    ],
    child: const TusApp(),
  ));

  if (launchPayload != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) => openTopic(launchPayload));
  }
}

class TusApp extends StatelessWidget {
  const TusApp({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.select<AppStore, int>((s) => s.settings.themeMode);
    return MaterialApp(
      title: 'TUS Defterim',
      debugShowCheckedModeBanner: false,
      navigatorKey: navKey,
      locale: const Locale('tr'),
      supportedLocales: const [Locale('tr')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][mode],
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  late int _tab = widget.initialTab;
  Timer? _beat;
  bool? _wasRunning;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _beat = Timer.periodic(const Duration(seconds: 60), (_) => _heartbeat(force: true));
    WidgetsBinding.instance.addPostFrameCallback((_) => _startupChecks());
  }

  /// Açılışta: veri dosyası geri yüklendiyse haber ver; kamera açıkken kapanan
  /// uygulamanın fotoğraflarını konusuna ekle.
  Future<void> _startupChecks() async {
    if (!mounted) return;
    final s = context.read<AppStore>();
    final notice = s.loadNotice;
    if (notice != null) {
      s.loadNotice = null;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Veri dosyası'),
          content: Text(notice),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Tamam'))],
        ),
      );
    }
    final n = await s.recoverLostPhotos();
    if (n > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$n fotoğraf kurtarıldı ve konusuna eklendi.')));
    }
  }

  @override
  void dispose() {
    _beat?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Kronometre durumunu arkadaşlara ve ana ekran widget'ına bildirir.
  void _heartbeat({bool force = false}) {
    if (!mounted) return;
    final s = context.read<AppStore>();
    final t = s.timer;
    final running = t.running && (!t.pomodoro || t.phase == 'work');
    if (!force && running == _wasRunning) return;
    _wasRunning = running;
    final since = DateTime.now().subtract(Duration(seconds: s.timerElapsed));
    context.read<SocialService>().studyHeartbeat(
          running: running,
          subject: s.subject(t.subjectId)?.name ?? 'Genel',
          since: since,
        );
    if (force) HomeWidgetSync.update(s);
  }

  void _announce() {
    final s = context.read<AppStore>();
    if (s.newBadges.isNotEmpty) {
      final ids = [...s.newBadges];
      s.newBadges.clear();
      celebrateBadges(context, ids);
    }
    if (s.freezeUsedNotice) {
      s.freezeUsedNotice = false;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Dün çalışamadın ama serin bozulmadı: bir dondurma hakkı kullanıldı.'),
      ));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Uygulamaya dönünce "x gün önce" yazıları ve hatırlatmalar güncellensin
    if (state == AppLifecycleState.resumed) {
      final s = context.read<AppStore>();
      s.refresh();
      Notif.scheduleReviews(s);
      final social = context.read<SocialService>();
      social.refreshCounts();
      social.syncStudy(s);
    }
  }

  @override
  Widget build(BuildContext context) {
    final running = context.select<AppStore, bool>((s) => s.timer.running);
    final dueCount = context.select<AppStore, int>((s) => s.dueTopics().length);
    final social = context.watch<SocialService>();
    final socialBadge = social.unread;
    final pending = context.select<AppStore, int>((s) => s.newBadges.length + (s.freezeUsedNotice ? 1 : 0));
    if (pending > 0) WidgetsBinding.instance.addPostFrameCallback((_) => _announce());
    if (running != _wasRunning) WidgetsBinding.instance.addPostFrameCallback((_) => _heartbeat());
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _tab,
        children: const [SubjectsScreen(), FeedScreen(), PlanScreen(), TimerScreen(), ProfileTab()],
      ),
      bottomNavigationBar: FloatingNavBar(
        index: _tab,
        onTap: (i) => setState(() => _tab = i),
        items: [
          NavItem(Icons.auto_stories_outlined, Icons.auto_stories_rounded, 'Dersler', badge: dueCount),
          NavItem(Icons.dynamic_feed_outlined, Icons.dynamic_feed_rounded, 'Akış', badge: socialBadge),
          const NavItem(Icons.event_note_outlined, Icons.event_note_rounded, 'Plan'),
          NavItem(Icons.timer_outlined, Icons.timer_rounded, 'Odak', dot: running),
          const NavItem(Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
        ],
      ),
    );
  }
}
