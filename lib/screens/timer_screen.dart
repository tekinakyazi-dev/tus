import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'questions_screen.dart';

class TimerScreen extends StatelessWidget {
  const TimerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tm = s.timer;
    final p = context.pal;
    final tt = Theme.of(context).textTheme;
    final today = DateTime.now();
    final sessions = s.sessionsOn(today);
    final isBreak = tm.pomodoro && tm.phase == 'break';
    final subName = s.subject(tm.subjectId)?.name ?? 'Genel';
    final subColor = tm.subjectId == null ? AppColors.primary : subjectColor(tm.subjectId);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            const PageHeader(subtitle: 'Kronometre ve pomodoro', title: 'Odak'),
            PillToggle<bool>(
              options: const [
                (false, 'Kronometre', Icons.timer_outlined),
                (true, 'Pomodoro', Icons.av_timer_rounded),
              ],
              value: tm.pomodoro,
              onChanged: s.timerIdle ? s.setPomodoro : null,
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ChoicePill(
                    label: 'Genel',
                    icon: Icons.all_inclusive_rounded,
                    selected: tm.subjectId == null,
                    onTap: () => s.setTimerSubject(null),
                  ),
                  for (final x in s.subjects)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoicePill(
                        label: x.name,
                        icon: subjectIcon(x.id),
                        color: subjectColor(x.id),
                        selected: tm.subjectId == x.id,
                        onTap: () => s.setTimerSubject(x.id),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 30),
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
                  label = isBreak ? 'MOLA' : 'ODAK · ${s.settings.pomodoroMin} DK';
                } else {
                  value = clamp01(s.secondsOn(today) / goalSec);
                  shown = el;
                  label = 'GÜNLÜK HEDEF %${(value * 100).round()}';
                }
                return Center(
                  child: ProgressRing(
                    value: value,
                    size: 272,
                    stroke: 18,
                    gradient: isBreak ? const [AppColors.green, AppColors.teal] : const [AppColors.violet, AppColors.primary],
                    color: AppColors.primary,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(label, style: tt.labelSmall),
                        const SizedBox(height: 6),
                        Text(
                          fmtClock(shown),
                          style: tt.displayMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                        ),
                        const SizedBox(height: 8),
                        PillTag(subName, color: subColor),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 30),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _CircleBtn(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Sıfırla (kaydetmeden)',
                  onTap: s.timerIdle
                      ? null
                      : () async {
                          final ok = await confirmDialog(context, 'Sıfırlansın mı?', 'Bu süre kaydedilmeyecek.',
                              ok: 'Sıfırla');
                          if (ok) s.timerReset();
                        },
                ),
                const SizedBox(width: 26),
                GestureDetector(
                  onTap: tm.running ? s.timerPause : s.timerStart,
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: isBreak ? const [AppColors.green, AppColors.teal] : AppColors.heroGradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isBreak ? AppColors.green : AppColors.primary).withAlpha(100),
                          blurRadius: 26,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Icon(tm.running ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 46),
                  ),
                ),
                const SizedBox(width: 26),
                isBreak
                    ? _CircleBtn(icon: Icons.skip_next_rounded, tooltip: 'Molayı atla', onTap: s.timerReset)
                    : _CircleBtn(
                        icon: Icons.stop_rounded,
                        tooltip: 'Bitir ve kaydet',
                        onTap: s.timerIdle
                            ? null
                            : () async {
                                // Kronometre açık unutulduysa saatlerce süre sorgusuz kaydedilmesin.
                                if (s.timerElapsed > 10 * 3600) {
                                  final ok = await confirmDialog(
                                    context,
                                    '${fmtDur(s.timerElapsed)} kaydedilsin mi?',
                                    'Kronometre çok uzun süredir açık, kapatmayı unutmuş olabilirsin. '
                                        'Doğru değilse vazgeçip sıfırla, sonra süreyi elle ekle.',
                                    ok: 'Kaydet',
                                  );
                                  if (!ok || !context.mounted) return;
                                }
                                final sec = s.timerFinish();
                                snack(context, sec > 0 ? '${fmtDur(sec)} kaydedildi' : 'Çok kısa, kaydedilmedi');
                              },
                      ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              tm.pomodoro
                  ? 'Odak ${s.settings.pomodoroMin} dk · mola ${s.settings.breakMin} dk. Süre bitince bildirim gelir.'
                  : 'Durdurunca ■ ile kaydet. Uygulamayı kapatsan da süre işlemeye devam eder.',
              textAlign: TextAlign.center,
              style: tt.bodySmall,
            ),
            const SizedBox(height: 22),
            ValueListenableBuilder<int>(
              valueListenable: s.tick,
              builder: (context, _, __) => _GoalCard(store: s),
            ),
            const SizedBox(height: 12),
            AppCard(
              onTap: () => push(context, const QuestionsScreen()),
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              child: Row(
                children: [
                  const IconBadge(Icons.quiz_rounded, color: AppColors.violet, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Soru takibi', style: tt.titleSmall),
                        Text(
                          s.questionsOn(today) == 0
                              ? 'Bugün soru kaydı yok'
                              : 'Bugün ${s.questionsOn(today)} soru çözdün',
                          style: tt.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Ekle'),
                    onPressed: () => showQuizEditor(context, subjectId: tm.subjectId),
                  ),
                ],
              ),
            ),
            SectionTitle(
              'Bugünkü çalışmalar',
              trailing: TextButton.icon(
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Elle ekle'),
                onPressed: () => showDialog<void>(context: context, builder: (_) => _ManualSessionDialog(store: s)),
              ),
            ),
            if (sessions.isEmpty)
              AppCard(
                child: Text(
                  'Henüz kayıt yok. Başlat\'a bas ya da telefonsuz çalıştığın süreyi elle ekle.',
                  style: tt.bodySmall?.copyWith(height: 1.5),
                  textAlign: TextAlign.center,
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < sessions.length; i++) ...[
                      if (i > 0) Divider(indent: 66, color: p.border),
                      Dismissible(
                        key: ValueKey(sessions[i].id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          color: AppColors.red,
                          child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                        ),
                        onDismissed: (_) {
                          final removed = sessions[i];
                          s.deleteSession(removed);
                          snack(context, 'Kayıt silindi',
                              action: SnackBarAction(label: 'Geri al', onPressed: () => s.restoreSession(removed)));
                        },
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
                          child: Row(
                            children: [
                              IconBadge(
                                subjectIcon(sessions[i].subjectId),
                                color: sessions[i].subjectId == null ? AppColors.primary : subjectColor(sessions[i].subjectId),
                                size: 38,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s.subject(sessions[i].subjectId)?.name ?? 'Genel', style: tt.titleSmall),
                                    Text(DateFormat('HH:mm').format(sessions[i].start), style: tt.bodySmall),
                                  ],
                                ),
                              ),
                              Text(fmtDur(sessions[i].seconds), style: tt.titleSmall),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CircleBtn extends StatelessWidget {
  const _CircleBtn({required this.icon, required this.onTap, required this.tooltip});
  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: RoundIconButton(icon, onTap: onTap, tooltip: tooltip, size: 58),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final today = store.secondsOn(DateTime.now());
    final goal = store.settings.dailyGoalMin * 60;
    final reached = today >= goal;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 10, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBadge(Icons.flag_rounded, color: AppColors.green, size: 34),
              const SizedBox(width: 10),
              Expanded(child: Text('Günlük hedef', style: tt.titleMedium)),
              TextButton(onPressed: () => _editGoal(context), child: const Text('Değiştir')),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: fmtDur(today), style: tt.headlineSmall),
                    TextSpan(text: '  /  ${fmtDur(goal)}', style: tt.labelMedium),
                  ]),
                ),
                const SizedBox(height: 10),
                SoftBar(value: today / goal, color: reached ? AppColors.green : AppColors.primary, height: 10),
                const SizedBox(height: 8),
                Text(reached ? 'Bugünkü hedef tamam, harikasın' : 'Kalan ${fmtDur(goal - today)}', style: tt.bodySmall),
              ],
            ),
          ),
        ],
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
              Text('${hours.toStringAsFixed(1)} saat', style: Theme.of(c).textTheme.headlineMedium),
              const SizedBox(height: 8),
              Slider(value: hours, min: 1, max: 14, divisions: 26, onChanged: (v) => set(() => hours = v)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Vazgeç')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => Navigator.pop(c, hours),
              child: const Text('Kaydet'),
            ),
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
  String? _error;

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
          InputDecorator(
            decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4)),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                isExpanded: true,
                value: _subjectId,
                borderRadius: BorderRadius.circular(16),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Genel / Deneme')),
                  for (final x in widget.store.subjects) DropdownMenuItem<String?>(value: x.id, child: Text(x.name)),
                ],
                onChanged: (v) => setState(() => _subjectId = v),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _min,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(hintText: 'Süre', suffixText: 'dk', errorText: _error),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () {
            final m = int.tryParse(_min.text.trim());
            if (m == null || m <= 0) return;
            if (m > 16 * 60) {
              setState(() => _error = 'Tek seferde en fazla 16 saat (960 dk) eklenebilir');
              return;
            }
            widget.store.addManualSession(m, _subjectId);
            Navigator.pop(context);
          },
          child: const Text('Ekle'),
        ),
      ],
    );
  }
}
