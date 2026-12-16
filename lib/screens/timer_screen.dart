import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../widgets.dart';

class TimerScreen extends StatelessWidget {
  const TimerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tm = s.timer;
    final cs = Theme.of(context).colorScheme;
    final today = DateTime.now();
    final sessions = s.sessionsOn(today);
    final isBreak = tm.pomodoro && tm.phase == 'break';

    return Scaffold(
      appBar: AppBar(title: const Text('Kronometre')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Center(
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Kronometre'), icon: Icon(Icons.timer_outlined)),
                ButtonSegment(value: true, label: Text('Pomodoro'), icon: Icon(Icons.av_timer)),
              ],
              selected: {tm.pomodoro},
              onSelectionChanged: s.timerIdle ? (v) => s.setPomodoro(v.first) : null,
            ),
          ),
          const SizedBox(height: 12),
          InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Hangi derse çalışıyorsun?',
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                isExpanded: true,
                value: tm.subjectId,
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Genel / Deneme')),
                  for (final x in s.subjects) DropdownMenuItem<String?>(value: x.id, child: Text(x.name)),
                ],
                onChanged: s.setTimerSubject,
              ),
            ),
          ),
          const SizedBox(height: 24),
          ValueListenableBuilder<int>(
            valueListenable: s.tick,
            builder: (context, _, __) {
              final el = s.timerElapsed;
              final goalSec = s.settings.dailyGoalMin * 60;
              final double value;
              final int shown;
              final String label;
              if (tm.pomodoro) {
                final target = s.pomodoroTarget;
                value = clamp01(el / target);
                shown = target - el < 0 ? 0 : target - el;
                label = isBreak ? 'Mola ☕' : 'Odak (${s.settings.pomodoroMin} dk)';
              } else {
                value = clamp01(s.secondsOn(today) / goalSec);
                shown = el;
                label = 'Günlük hedefin %${(value * 100).round()}';
              }
              return Center(
                child: SizedBox(
                  width: 250,
                  height: 250,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: value,
                        strokeWidth: 14,
                        strokeCap: StrokeCap.round,
                        color: isBreak ? Colors.green : cs.primary,
                        backgroundColor: cs.primary.withAlpha(30),
                      ),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              fmtClock(shown),
                              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            Text(label, style: Theme.of(context).textTheme.bodyMedium),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 56,
                child: s.timerIdle
                    ? null
                    : IconButton.outlined(
                        tooltip: 'Sıfırla (kaydetmeden)',
                        icon: const Icon(Icons.refresh),
                        onPressed: () async {
                          final ok = await confirmDialog(context, 'Sıfırlansın mı?', 'Bu süre kaydedilmeyecek.',
                              ok: 'Sıfırla');
                          if (ok) s.timerReset();
                        },
                      ),
              ),
              const SizedBox(width: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(22),
                  backgroundColor: isBreak ? Colors.green : null,
                ),
                onPressed: tm.running ? s.timerPause : s.timerStart,
                child: Icon(tm.running ? Icons.pause : Icons.play_arrow, size: 40),
              ),
              const SizedBox(width: 20),
              SizedBox(
                width: 56,
                child: isBreak
                    ? IconButton.filledTonal(
                        tooltip: 'Molayı atla',
                        icon: const Icon(Icons.skip_next),
                        onPressed: s.timerReset,
                      )
                    : s.timerIdle
                        ? null
                        : IconButton.filledTonal(
                            tooltip: 'Bitir ve kaydet',
                            icon: const Icon(Icons.stop),
                            onPressed: () {
                              final sec = s.timerFinish();
                              snack(context, sec > 0 ? '${fmtDur(sec)} kaydedildi 💪' : 'Çok kısa, kaydedilmedi');
                            },
                          ),
              ),
            ],
          ),
          if (tm.pomodoro)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Odak ${s.settings.pomodoroMin} dk · Mola ${s.settings.breakMin} dk — süre bitince bildirim gelir. '
                'Süreleri Ayarlar\'dan değiştirebilirsin.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 24),
          ValueListenableBuilder<int>(
            valueListenable: s.tick,
            builder: (context, _, __) => _GoalCard(store: s),
          ),
          SectionHeader(
            'BUGÜNKÜ ÇALIŞMALAR',
            trailing: TextButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Elle ekle'),
              onPressed: () => showDialog<void>(context: context, builder: (_) => _ManualSessionDialog(store: s)),
            ),
          ),
          if (sessions.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Henüz kayıt yok. Başlat tuşuna bas ya da kütüphanede çalıştığın süreyi elle ekle.',
                  textAlign: TextAlign.center),
            ),
          for (final x in sessions)
            Dismissible(
              key: ValueKey(x.id),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                color: Colors.red,
                child: const Icon(Icons.delete_outline, color: Colors.white),
              ),
              onDismissed: (_) => s.deleteSession(x),
              child: ListTile(
                leading: Icon(subjectIcon(x.subjectId),
                    color: s.subject(x.subjectId) == null ? null : Color(s.subject(x.subjectId)!.color)),
                title: Text(s.subject(x.subjectId)?.name ?? 'Genel / Deneme'),
                subtitle: Text(DateFormat('HH:mm').format(x.start)),
                trailing: Text(fmtDur(x.seconds), style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final today = store.secondsOn(DateTime.now());
    final goal = store.settings.dailyGoalMin * 60;
    final reached = today >= goal;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Günlük hedef', style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                TextButton.icon(
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Değiştir'),
                  onPressed: () => _editGoal(context),
                ),
              ],
            ),
            Text('${fmtDur(today)} / ${fmtDur(goal)}', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: clamp01(today / goal),
                minHeight: 10,
                color: reached ? Colors.green : null,
              ),
            ),
            const SizedBox(height: 6),
            Text(reached ? 'Bugünkü hedef tamam! 🎉' : 'Kalan: ${fmtDur(goal - today)}'),
          ],
        ),
      ),
    );
  }

  Future<void> _editGoal(BuildContext context) async {
    var hours = store.settings.dailyGoalMin / 60;
    final r = await showDialog<double>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Günlük çalışma hedefi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${hours.toStringAsFixed(1)} saat', style: Theme.of(c).textTheme.headlineSmall),
              Slider(
                value: hours,
                min: 1,
                max: 14,
                divisions: 26,
                onChanged: (v) => set(() => hours = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(c, hours), child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (r != null) store.updateSettings((x) => x.dailyGoalMin = (r * 60).round());
  }
}

class _ManualSessionDialog extends StatefulWidget {
  const _ManualSessionDialog({required this.store});
  final AppStore store;

  @override
  State<_ManualSessionDialog> createState() => _ManualSessionDialogState();
}

class _ManualSessionDialogState extends State<_ManualSessionDialog> {
  final _min = TextEditingController();
  String? _subjectId;

  @override
  void dispose() {
    _min.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Çalışma süresi ekle'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButton<String?>(
            isExpanded: true,
            value: _subjectId,
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Genel / Deneme')),
              for (final x in widget.store.subjects) DropdownMenuItem<String?>(value: x.id, child: Text(x.name)),
            ],
            onChanged: (v) => setState(() => _subjectId = v),
          ),
          TextField(
            controller: _min,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Süre (dakika)'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
          onPressed: () {
            final m = int.tryParse(_min.text.trim());
            if (m == null || m <= 0) return;
            widget.store.addManualSession(m, _subjectId);
            Navigator.pop(context);
          },
          child: const Text('Ekle'),
        ),
      ],
    );
  }
}
