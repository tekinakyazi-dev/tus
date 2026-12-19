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
  static const _reviewBase = 100; // 100..113: önümüzdeki 14 günün hatırlatmaları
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

  /// Kaç günlük hatırlatma önceden kurulur. Uygulama her açıldığında ve her
  /// tekrarda yeniden kurulur; uzun süre açılmasa da iki hafta boyunca hatırlatır.
  static const reviewDays = 14;

  /// Her gün seçilen saatte bir hatırlatma kurar: o gün tekrar zamanı gelen konu
  /// sayısı ve en uzun süredir bakılmayan konu. Hatırlatacak bir şey yoksa o gün
  /// bildirim gelmez.
  static Future<void> scheduleReviews(AppStore s) async {
    if (!_ready) return;
    try {
      for (var i = 0; i < reviewDays; i++) {
        await _p.cancel(id: _reviewBase + i);
      }
      if (!s.settings.notifOn) return;
      for (final r in reviewPlan(s, DateTime.now())) {
        await _p.zonedSchedule(
          id: _reviewBase + r.index,
          title: r.title,
          body: r.body,
          scheduledDate: _at(r.when),
          notificationDetails: _reviewDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: r.topicId,
        );
      }
    } catch (e) {
      debugPrint('Hatırlatmalar kurulamadı: $e');
    }
  }

  /// Önümüzdeki günlerin hatırlatma metinleri (test edilebilsin diye ayrı).
  static List<ReviewReminder> reviewPlan(AppStore s, DateTime now) {
    final out = <ReviewReminder>[];
    final stale = s.staleTopics();
    final withContent = s.allTopics.where((t) => t.nextDue != null).toList();
    if (withContent.isEmpty) return out;

    var first = DateTime(now.year, now.month, now.day, s.settings.notifHour, s.settings.notifMinute);
    if (!first.isAfter(now)) first = DateTime(first.year, first.month, first.day + 1, first.hour, first.minute);

    for (var i = 0; i < reviewDays; i++) {
      final when = DateTime(first.year, first.month, first.day + i, first.hour, first.minute);
      final day = dateOnly(when);
      final due = withContent.where((t) => !t.nextDue!.isAfter(day)).toList()
        ..sort((a, b) => a.nextDue!.compareTo(b.nextDue!));
      String name(Topic t) => '${s.subject(t.subjectId)?.name ?? ''} › ${t.title}';
      final st = stale.isEmpty ? null : stale[i % stale.length];
      if (due.isNotEmpty) {
        final pick = st ?? due.first;
        final body = st != null
            ? 'En uzun süredir bakmadığın: ${name(st)} (${(st.daysSince ?? 0) + daysBetween(now, when)} gün).'
            : 'Sırada: ${name(pick)}.';
        out.add(ReviewReminder(i, when, 'Bugün ${due.length} konunun tekrar zamanı', body, pick.id));
      } else if (st != null) {
        final days = (st.daysSince ?? 0) + daysBetween(now, when);
        out.add(ReviewReminder(i, when, 'Uzun süredir tekrar etmiyorsunuz',
            '${name(st)} — $days gündür bakmadın. Bir göz atmaya ne dersin?', st.id));
      }
    }
    return out;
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

class ReviewReminder {
  const ReviewReminder(this.index, this.when, this.title, this.body, this.topicId);
  final int index;
  final DateTime when;
  final String title;
  final String body;
  final String topicId;
}
