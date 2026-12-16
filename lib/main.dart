import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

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
  Intl.defaultLocale = 'tr';
  await initializeDateFormatting('tr');
  await Notif.init(onTap: openTopic);

  final store = AppStore();
  await store.load();
  Notif.scheduleReviews(store);
  final launchPayload = await Notif.launchPayload();

  final social = SocialService();
  try {
    await SocialService.initialize();
    await social.start();
  } catch (e) {
    debugPrint('Sosyal özellikler başlatılamadı: $e');
  }
  social.syncStudy(store);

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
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
