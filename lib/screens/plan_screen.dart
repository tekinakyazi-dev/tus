import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'daily_screen.dart';
import 'topic_detail_screen.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  DateTime _day = dateOnly(DateTime.now());

  void _shiftWeek(int dir) => setState(() => _day = DateTime(_day.year, _day.month, _day.day + 7 * dir));

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tt = Theme.of(context).textTheme;
    final key = dayKey(_day);
    final items = s.plansFor(key);
    final done = items.where((p) => p.done).length;
    final plannedMin = items.fold<int>(0, (a, p) => a + (p.minutes ?? 0));
    final isToday = key == dayKey(DateTime.now());
    final leftover = isToday ? s.overduePlans(key).length : 0;
    final due = isToday ? s.dueTopics().length : 0;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            PageHeader(
              subtitle: DateFormat('MMMM y').format(_day),
              title: 'Plan',
              actions: [
                RoundIconButton(
                  Icons.calendar_month_rounded,
                  tooltip: 'Tarih seç',
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _day,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2035),
                    );
                    if (d != null) setState(() => _day = dateOnly(d));
                  },
                ),
                RoundIconButton(
                  Icons.add_rounded,
                  filled: true,
                  tooltip: 'Görev ekle',
                  onTap: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => _AddPlanSheet(dateKey: key),
                  ),
                ),
              ],
            ),
            GestureDetector(
              onHorizontalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v.abs() > 200) _shiftWeek(v < 0 ? 1 : -1);
              },
              child: _WeekStrip(selected: _day, onSelect: (d) => setState(() => _day = d)),
            ),
            if (isToday) const DailyBanner(),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(isToday ? 'Bugün' : DateFormat('d MMMM, EEEE').format(_day), style: tt.titleLarge),
                ),
                if (!isToday)
                  TextButton(
                    onPressed: () => setState(() => _day = dateOnly(DateTime.now())),
                    child: const Text('Bugüne dön'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isNotEmpty) _ProgressCard(done: done, total: items.length, plannedMin: plannedMin),
            if (leftover > 0)
              _ActionBanner(
                icon: Icons.move_down_rounded,
                color: AppColors.red,
                text: 'Önceki günlerden $leftover görev kaldı',
                action: 'Bugüne taşı',
                onTap: () => s.carryOver(key),
              ),
            if (due > 0)
              _ActionBanner(
                icon: Icons.replay_rounded,
                color: AppColors.orange,
                text: '$due konunun tekrar zamanı geldi',
                action: 'Plana ekle',
                onTap: () {
                  final n = s.addDueToPlan(key);
                  snack(context, n == 0 ? 'Hepsi zaten planda' : '$n konu plana eklendi');
                },
              ),
            if (items.isEmpty)
              const EmptyState(
                icon: Icons.event_available_rounded,
                title: 'Bu gün boş',
                text: 'Sağ üstteki + ile görev ekle.\nGörevleri ders ve konulara bağlayabilirsin.',
              ),
            for (final p in items) _PlanTile(item: p),
          ],
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.done, required this.total, required this.plannedMin});
  final int done, total, plannedMin;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final v = total == 0 ? 0.0 : done / total;
    final all = done == total;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          ProgressRing(
            value: v,
            size: 58,
            stroke: 7,
            color: all ? AppColors.green : AppColors.primary,
            child: Text('%${(v * 100).round()}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(all ? 'Hepsi tamam, eline sağlık' : '${total - done} görev kaldı', style: tt.titleMedium),
                const SizedBox(height: 3),
                Text(
                  plannedMin > 0 ? '$done/$total tamamlandı · planlanan ${fmtDur(plannedMin * 60)}' : '$done/$total tamamlandı',
                  style: tt.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionBanner extends StatelessWidget {
  const _ActionBanner({
    required this.icon,
    required this.color,
    required this.text,
    required this.action,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String text, action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      color: color.withAlpha(context.pal.isDark ? 40 : 20),
      border: false,
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleSmall)),
          TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(foregroundColor: color),
            child: Text(action),
          ),
        ],
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.item});
  final PlanItem item;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final p = context.pal;
    final tt = Theme.of(context).textTheme;
    final sub = s.subject(item.subjectId);
    final topic = s.topic(item.topicId);
    final info = [
      if (sub != null) sub.name,
      if (topic != null && topic.title != item.title) topic.title,
      if (item.minutes != null) '${item.minutes} dk',
    ].join(' · ');

    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(top: 10),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(22)),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) {
        s.deletePlan(item);
        snack(context, 'Görev silindi', action: SnackBarAction(label: 'Geri al', onPressed: () => s.addPlan(item)));
      },
      child: AppCard(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
        onTap: () => s.togglePlan(item),
        child: Row(
          children: [
            CheckCircle(done: item.done, onTap: () => s.togglePlan(item)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: tt.titleSmall?.copyWith(
                      fontSize: 15,
                      color: item.done ? p.muted : null,
                      decoration: item.done ? TextDecoration.lineThrough : null,
                      decorationColor: p.muted,
                    ),
                  ),
                  if (info.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(info, style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ],
              ),
            ),
            if (sub != null) IconBadge(subjectIcon(sub.id), color: subjectColor(sub.id), size: 34),
            if (topic != null)
              IconButton(
                tooltip: 'Konuyu aç',
                icon: Icon(Icons.arrow_forward_ios_rounded, size: 16, color: p.muted),
                onPressed: () => push(context, TopicDetailScreen(topicId: topic.id)),
              ),
          ],
        ),
      ),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.selected, required this.onSelect});
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final start = DateTime(selected.year, selected.month, selected.day - (selected.weekday - 1));
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(child: _dayCell(context, DateTime(start.year, start.month, start.day + i))),
      ],
    );
  }

  Widget _dayCell(BuildContext context, DateTime d) {
    final s = context.read<AppStore>();
    final p = context.pal;
    final items = s.plansFor(dayKey(d));
    final sel = dayKey(d) == dayKey(selected);
    final today = dayKey(d) == dayKey(DateTime.now());
    final allDone = items.isNotEmpty && items.every((x) => x.done);
    final fg = sel ? Colors.white : p.text;

    return GestureDetector(
      onTap: () => onSelect(d),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: sel ? AppColors.primary : p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: sel ? AppColors.primary : (today ? AppColors.primary.withAlpha(140) : p.border), width: today && !sel ? 1.5 : 1),
          boxShadow: sel
              ? [BoxShadow(color: AppColors.primary.withAlpha(80), blurRadius: 14, offset: const Offset(0, 6))]
              : null,
        ),
        child: Column(
          children: [
            Text(DateFormat('E').format(d),
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: sel ? Colors.white70 : p.muted)),
            const SizedBox(height: 4),
            Text('${d.day}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fg)),
            const SizedBox(height: 5),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: items.isEmpty
                    ? Colors.transparent
                    : (allDone ? AppColors.green : (sel ? Colors.white : AppColors.primary)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddPlanSheet extends StatefulWidget {
  const _AddPlanSheet({required this.dateKey});
  final String dateKey;

  @override
  State<_AddPlanSheet> createState() => _AddPlanSheetState();
}

class _AddPlanSheetState extends State<_AddPlanSheet> {
  final _title = TextEditingController();
  final _min = TextEditingController();
  String? _subjectId;
  String? _topicId;

  @override
  void dispose() {
    _title.dispose();
    _min.dispose();
    super.dispose();
  }

  void _save() {
    final s = context.read<AppStore>();
    var title = _title.text.trim();
    if (title.isEmpty) title = s.topic(_topicId)?.title ?? s.subject(_subjectId)?.name ?? '';
    if (title.isEmpty) return;
    s.addPlan(PlanItem(
      id: newId(),
      date: widget.dateKey,
      title: title,
      subjectId: _subjectId,
      topicId: _topicId,
      minutes: int.tryParse(_min.text.trim()),
    ));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final tt = Theme.of(context).textTheme;
    final sub = s.subject(_subjectId);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Yeni görev', style: tt.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _title,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Örn. 100 soru çöz, deneme analizi…'),
            ),
            const SizedBox(height: 18),
            Text('Ders', style: tt.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final x in s.subjects)
                  ChoicePill(
                    label: x.name,
                    color: subjectColor(x.id),
                    selected: _subjectId == x.id,
                    onTap: () => setState(() {
                      _subjectId = _subjectId == x.id ? null : x.id;
                      _topicId = null;
                    }),
                  ),
              ],
            ),
            if (sub != null) ...[
              const SizedBox(height: 18),
              Text('Konu (isteğe bağlı)', style: tt.labelMedium),
              const SizedBox(height: 8),
              InputDecorator(
                decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4)),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    isExpanded: true,
                    value: _topicId,
                    borderRadius: BorderRadius.circular(16),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('Konu seçme')),
                      for (final t in sub.topics)
                        DropdownMenuItem<String?>(
                          value: t.id,
                          child: Text(t.section == null ? t.title : '${t.title} · ${t.section}',
                              overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _topicId = v),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Text('Süre (isteğe bağlı)', style: tt.labelMedium),
            const SizedBox(height: 8),
            TextField(
              controller: _min,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: 'Dakika', suffixText: 'dk'),
            ),
            const SizedBox(height: 22),
            FilledButton(onPressed: _save, child: const Text('Plana ekle')),
          ],
        ),
      ),
    );
  }
}
