import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';
import 'store.dart';

/// Yerel bildirimler: "uzun süredir tekrar etmiyorsunuz" hatırlatmaları ve
/// pomodoro bitiş uyarısı. İnternet ya da sunucu gerektirmez.
class Notif {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _reviewBase = 100; // 100..106: önümüzdeki 7 günün hatırlatmaları
  static const _pomodoroId = 900;

  static const _reviewDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'tekrar',
      'Tekrar hatırlatmaları',
      channelDescription: 'Uzun süredir tekrar edilmeyen konular',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  static const _timerDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'sayac',
      'Pomodoro',
      channelDescription: 'Odak ve mola bitiş uyarıları',
      importance: Importance.max,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  static Future<void> init({required void Function(String? payload) onTap}) async {
    try {
      tzdata.initializeTimeZones();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );
      await _p.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (r) => onTap(r.payload),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Bildirimler başlatılamadı: $e');
    }
  }

  /// Uygulama bir bildirime dokunularak açıldıysa o bildirimin konu kimliği.
  static Future<String?> launchPayload() async {
    if (!_ready) return null;
    try {
      final d = await _p.getNotificationAppLaunchDetails();
      if (d != null && d.didNotificationLaunchApp) return d.notificationResponse?.payload;
    } catch (_) {}
    return null;
  }

  static Future<bool> requestPermission() async {
    if (!_ready) return false;
    try {
      final android = _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.requestNotificationsPermission() ?? false;
      final ios = _p.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) return await ios.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    } catch (e) {
      debugPrint('İzin istenemedi: $e');
    }
    return false;
  }

  /// Telefonun saat dilimi ne olursa olsun, yerel saati kesin bir ana çevirir.
  static tz.TZDateTime _at(DateTime local) => tz.TZDateTime.from(local, tz.UTC);

  /// Önümüzdeki 7 gün için, her gün seçilen saatte en uzun süredir
  /// bakılmayan konudan bir hatırlatma kurar. Tekrar yapılınca yeniden kurulur.
  static Future<void> scheduleReviews(AppStore s) async {
    if (!_ready) return;
    try {
      for (var i = 0; i < 7; i++) {
        await _p.cancel(id: _reviewBase + i);
      }
      if (!s.settings.notifOn) return;
      final stale = s.staleTopics();
      if (stale.isEmpty) return;

      final now = DateTime.now();
      var first = DateTime(now.year, now.month, now.day, s.settings.notifHour, s.settings.notifMinute);
      if (!first.isAfter(now)) first = DateTime(first.year, first.month, first.day + 1, first.hour, first.minute);

      for (var i = 0; i < 7; i++) {
        final t = stale[i % stale.length];
        final when = DateTime(first.year, first.month, first.day + i, first.hour, first.minute);
        final days = (t.daysSince ?? 0) + daysBetween(now, when);
        final sub = s.subject(t.subjectId)?.name ?? '';
        await _p.zonedSchedule(
          id: _reviewBase + i,
          title: 'Uzun süredir tekrar etmiyorsunuz',
          body: '$sub › ${t.title} — $days gündür bakmadın. Bir göz atmaya ne dersin?',
          scheduledDate: _at(when),
          notificationDetails: _reviewDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: t.id,
        );
      }
    } catch (e) {
      debugPrint('Hatırlatmalar kurulamadı: $e');
    }
  }

  static Future<void> schedulePomodoro(DateTime at, String title, String body) async {
    if (!_ready) return;
    await requestPermission();
    Future<void> go(AndroidScheduleMode mode) => _p.zonedSchedule(
          id: _pomodoroId,
          title: title,
          body: body,
          scheduledDate: _at(at),
          notificationDetails: _timerDetails,
          androidScheduleMode: mode,
        );
    try {
      await go(AndroidScheduleMode.exactAllowWhileIdle);
    } catch (_) {
      // Tam zamanlı alarm izni yoksa birkaç dakika sapabilen moda geç
      try {
        await go(AndroidScheduleMode.inexactAllowWhileIdle);
      } catch (e) {
        debugPrint('Pomodoro bildirimi kurulamadı: $e');
      }
    }
  }

  static Future<void> cancelPomodoro() async {
    if (!_ready) return;
    try {
      await _p.cancel(id: _pomodoroId);
    } catch (_) {}
  }

  static Future<void> showNow(String title, String body, {String? payload}) async {
    if (!_ready) return;
    try {
      await _p.show(id: 1, title: title, body: body, notificationDetails: _reviewDetails, payload: payload);
    } catch (e) {
      debugPrint('Bildirim gösterilemedi: $e');
    }
  }
}
