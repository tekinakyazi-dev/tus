import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../notifications.dart';
import '../store.dart';
import '../widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final st = s.settings;
    String two(int v) => v.toString().padLeft(2, '0');

    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: SectionHeader('BİLDİRİMLER')),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: const Text('Tekrar hatırlatmaları'),
            subtitle: const Text('Uzun süredir tekrar etmediğin konudan günde bir bildirim'),
            value: st.notifOn,
            onChanged: (v) async {
              final messenger = ScaffoldMessenger.of(context);
              if (v) {
                final ok = await Notif.requestPermission();
                if (!ok) {
                  messenger.showSnackBar(const SnackBar(
                      content: Text('Bildirim izni verilmedi. Telefon ayarlarından uygulamaya izin verebilirsin.')));
                  return;
                }
              }
              s.updateSettings((x) => x.notifOn = v);
            },
          ),
          ListTile(
            enabled: st.notifOn,
            leading: const Icon(Icons.access_time),
            title: const Text('Bildirim saati'),
            trailing: Text('${two(st.notifHour)}:${two(st.notifMinute)}', style: const TextStyle(fontSize: 16)),
            onTap: () async {
              final t = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: st.notifHour, minute: st.notifMinute),
              );
              if (t != null) {
                s.updateSettings((x) {
                  x.notifHour = t.hour;
                  x.notifMinute = t.minute;
                });
              }
            },
          ),
          ListTile(
            enabled: st.notifOn,
            leading: const Icon(Icons.history),
            title: Text('"Uzun süre" sayılacak gün: ${st.staleDays}'),
            subtitle: Slider(
              value: st.staleDays.toDouble(),
              min: 3,
              max: 30,
              divisions: 27,
              label: '${st.staleDays} gün',
              onChanged: st.notifOn
                  ? (v) => s.updateSettings((x) => x.staleDays = v.round(), reschedule: false)
                  : null,
              onChangeEnd: (_) => Notif.scheduleReviews(s),
            ),
          ),
          ListTile(
            enabled: st.notifOn,
            leading: const Icon(Icons.send_outlined),
            title: const Text('Deneme bildirimi gönder'),
            onTap: () {
              final stale = s.staleTopics();
              if (stale.isEmpty) {
                Notif.showNow('Uzun süredir tekrar etmiyorsunuz', 'Örnek: Biyokimya › Vitaminler — 12 gündür bakmadın.');
              } else {
                final t = stale.first;
                Notif.showNow(
                  'Uzun süredir tekrar etmiyorsunuz',
                  '${s.subject(t.subjectId)?.name ?? ''} › ${t.title} — ${t.daysSince} gündür bakmadın.',
                  payload: t.id,
                );
              }
            },
          ),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: SectionHeader('SINAV VE HEDEF')),
          ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: const Text('Sınav tarihi'),
            subtitle: Text(st.examDate == null
                ? 'Ayarlanmadı — geri sayım için seç'
                : DateFormat('d MMMM y').format(DateTime.parse(st.examDate!))),
            trailing: st.examDate == null
                ? null
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => s.updateSettings((x) => x.examDate = null),
                  ),
            onTap: () async {
              final now = DateTime.now();
              final d = await showDatePicker(
                context: context,
                initialDate: st.examDate == null || DateTime.parse(st.examDate!).isBefore(dateOnly(now))
                    ? now.add(const Duration(days: 90))
                    : DateTime.parse(st.examDate!),
                firstDate: dateOnly(now),
                lastDate: DateTime(now.year + 3),
              );
              if (d != null) s.updateSettings((x) => x.examDate = dayKey(d));
            },
          ),
          ListTile(
            leading: const Icon(Icons.track_changes),
            title: Text('Günlük çalışma hedefi: ${fmtDur(st.dailyGoalMin * 60)}'),
            subtitle: Slider(
              value: st.dailyGoalMin / 60,
              min: 1,
              max: 14,
              divisions: 26,
              onChanged: (v) => s.updateSettings((x) => x.dailyGoalMin = (v * 60).round(), reschedule: false),
            ),
          ),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: SectionHeader('POMODORO')),
          _Stepper(
            icon: Icons.center_focus_strong_outlined,
            label: 'Odak süresi',
            value: st.pomodoroMin,
            step: 5,
            min: 10,
            max: 120,
            onChanged: (v) => s.updateSettings((x) => x.pomodoroMin = v),
          ),
          _Stepper(
            icon: Icons.coffee_outlined,
            label: 'Mola süresi',
            value: st.breakMin,
            step: 5,
            min: 5,
            max: 60,
            onChanged: (v) => s.updateSettings((x) => x.breakMin = v),
          ),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: SectionHeader('GÖRÜNÜM')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Sistem'), icon: Icon(Icons.brightness_auto)),
                ButtonSegment(value: 1, label: Text('Açık'), icon: Icon(Icons.light_mode_outlined)),
                ButtonSegment(value: 2, label: Text('Koyu'), icon: Icon(Icons.dark_mode_outlined)),
              ],
              selected: {st.themeMode},
              onSelectionChanged: (v) => s.updateSettings((x) => x.themeMode = v.first),
            ),
          ),
          const SizedBox(height: 24),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Tüm notların ve fotoğrafların sadece bu telefonda saklanır; internet gerekmez. '
              'Uygulamayı silersen veriler de silinir.',
              style: TextStyle(color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.icon,
    required this.label,
    required this.value,
    required this.step,
    required this.min,
    required this.max,
    required this.onChanged,
  });
  final IconData icon;
  final String label;
  final int value, step, min, max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: value - step >= min ? () => onChanged(value - step) : null,
          ),
          SizedBox(width: 56, child: Text('$value dk', textAlign: TextAlign.center)),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: value + step <= max ? () => onChanged(value + step) : null,
          ),
        ],
      ),
    );
  }
}
