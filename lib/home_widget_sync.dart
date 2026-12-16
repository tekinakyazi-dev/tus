import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import 'store.dart';
import 'widgets.dart';

/// Android ana ekran widget'ına güncel bilgileri yazar.
class HomeWidgetSync {
  static Timer? _t;

  static void schedule(AppStore s) {
    _t?.cancel();
    _t = Timer(const Duration(seconds: 2), () => update(s));
  }

  static Future<void> update(AppStore s) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final exam = s.daysToExam;
      await HomeWidget.saveWidgetData<String>('days', exam == null ? '—' : '$exam');
      await HomeWidget.saveWidgetData<String>('days_label', exam == null ? 'Sınav tarihini ekle' : "TUS'a kalan gün");
      await HomeWidget.saveWidgetData<String>('today', fmtDur(s.secondsOn(DateTime.now())));
      await HomeWidget.saveWidgetData<String>('due', '${s.dueTopics().length + s.dueCards().length}');
      await HomeWidget.saveWidgetData<String>('streak', '${s.streak}');
      await HomeWidget.updateWidget(androidName: 'TusWidgetProvider');
    } catch (e) {
      debugPrint('Widget güncellenemedi: $e');
    }
  }
}
