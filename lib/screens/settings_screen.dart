import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../notifications.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import '../social/terms_screen.dart';
import 'backup_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final st = s.settings;
    final p = context.pal;
    final tt = Theme.of(context).textTheme;
    String two(int v) => v.toString().padLeft(2, '0');

    Widget group(String title, List<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 22, 6, 8),
              child: Text(title.toUpperCase(), style: tt.labelSmall),
            ),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) Divider(indent: 64, color: p.border),
                    children[i],
                  ],
                ],
              ),
            ),
          ],
        );

    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
        children: [
          const PageHeader(title: 'Ayarlar'),
          group('Verilerin', [
            ListTile(
              leading: IconBadge(Icons.backup_rounded,
                  color: backupOverdue(s) ? AppColors.orange : AppColors.green, size: 36),
              title: const Text('Yedekle ve geri yükle'),
              subtitle: Text(lastBackupText(s)),
              trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
              onTap: () => push(context, const BackupScreen()),
            ),
          ]),
          group('Bildirimler', [
            SwitchListTile(
              secondary: const IconBadge(Icons.notifications_active_rounded, color: AppColors.orange, size: 36),
              title: const Text('Tekrar hatırlatmaları'),
              subtitle: const Text('Tekrar zamanı gelen ve uzun süredir bakmadığın konular için günde bir bildirim'),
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
              leading: const IconBadge(Icons.access_time_rounded, color: AppColors.primary, size: 36),
              title: const Text('Bildirim saati'),
              trailing: Text('${two(st.notifHour)}:${two(st.notifMinute)}', style: tt.titleMedium),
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
              leading: const IconBadge(Icons.history_rounded, color: AppColors.violet, size: 36),
              title: Text('${st.staleDays} gün bakılmazsa hatırlat'),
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
              leading: const IconBadge(Icons.send_rounded, color: AppColors.green, size: 36),
              title: const Text('Deneme bildirimi gönder'),
              trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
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
          ]),
          group('Sınav ve hedef', [
            ListTile(
              leading: const IconBadge(Icons.flag_rounded, color: AppColors.red, size: 36),
              title: const Text('Sınav tarihi'),
              subtitle: Text(st.examDate == null
                  ? 'Geri sayım için seç'
                  : DateFormat('d MMMM y').format(DateTime.parse(st.examDate!))),
              trailing: st.examDate == null
                  ? Icon(Icons.chevron_right_rounded, color: p.muted)
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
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
              leading: const IconBadge(Icons.track_changes_rounded, color: AppColors.green, size: 36),
              title: Text('Günlük hedef: ${fmtDur(st.dailyGoalMin * 60)}'),
              subtitle: Slider(
                value: st.dailyGoalMin / 60,
                min: 1,
                max: 14,
                divisions: 26,
                onChanged: (v) => s.updateSettings((x) => x.dailyGoalMin = (v * 60).round(), reschedule: false),
              ),
            ),
          ]),
          group('Pomodoro', [
            _Stepper(
              icon: Icons.center_focus_strong_rounded,
              color: AppColors.primary,
              label: 'Odak süresi',
              value: st.pomodoroMin,
              step: 5,
              min: 10,
              max: 120,
              onChanged: (v) => s.updateSettings((x) => x.pomodoroMin = v),
            ),
            _Stepper(
              icon: Icons.coffee_rounded,
              color: AppColors.amber,
              label: 'Mola süresi',
              value: st.breakMin,
              step: 5,
              min: 5,
              max: 60,
              onChanged: (v) => s.updateSettings((x) => x.breakMin = v),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 22, 6, 8),
            child: Text('GÖRÜNÜM', style: tt.labelSmall),
          ),
          PillToggle<int>(
            options: const [
              (0, 'Sistem', Icons.brightness_auto_rounded),
              (1, 'Açık', Icons.light_mode_rounded),
              (2, 'Koyu', Icons.dark_mode_rounded),
            ],
            value: st.themeMode,
            onChanged: (v) => s.updateSettings((x) => x.themeMode = v),
          ),
          group('Yasal', [
            ListTile(
              leading: const IconBadge(Icons.gavel_rounded, color: AppColors.primary, size: 36),
              title: const Text('Kullanım Koşulları'),
              trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
              onTap: () => push(context, const TermsScreen()),
            ),
            ListTile(
              leading: const IconBadge(Icons.privacy_tip_rounded, color: AppColors.green, size: 36),
              title: const Text('Aydınlatma Metni'),
              trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
              onTap: () => push(context, const TermsScreen(privacy: true)),
            ),
            ListTile(
              leading: const IconBadge(Icons.code_rounded, color: AppColors.violet, size: 36),
              title: const Text('Açık kaynak lisansları'),
              trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
              onTap: () => showLicensePage(context: context, applicationName: 'TUS Defterim'),
            ),
          ]),
          const SizedBox(height: 28),
          Text(
            'Tüm notların ve fotoğrafların yalnızca bu telefonda saklanır, internet gerekmez. '
            'Uygulamayı silersen veriler de silinir; bu yüzden ara ara yedek al.',
            style: tt.bodySmall?.copyWith(height: 1.5),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.step,
    required this.min,
    required this.max,
    required this.onChanged,
  });
  final IconData icon;
  final Color color;
  final String label;
  final int value, step, min, max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget btn(IconData i, VoidCallback? f) => Material(
          color: p.surface2,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: f,
            child: SizedBox(width: 34, height: 34, child: Icon(i, size: 18, color: f == null ? p.muted : p.text)),
          ),
        );
    return ListTile(
      leading: IconBadge(icon, color: color, size: 36),
      title: Text(label),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove_rounded, value - step >= min ? () => onChanged(value - step) : null),
          SizedBox(
            width: 58,
            child: Text('$value dk', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleSmall),
          ),
          btn(Icons.add_rounded, value + step <= max ? () => onChanged(value + step) : null),
        ],
      ),
    );
  }
}
