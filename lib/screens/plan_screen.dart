import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../widgets.dart';
import 'topic_detail_screen.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  DateTime _day = dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final key = dayKey(_day);
    final items = s.plansFor(key);
    final done = items.where((p) => p.done).length;
    final plannedMin = items.fold<int>(0, (a, p) => a + (p.minutes ?? 0));
    final isToday = key == dayKey(DateTime.now());
    final leftover = isToday ? s.overduePlans(key).length : 0;
    final due = isToday ? s.dueTopics().length : 0;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Günlük Plan'),
        actions: [
          if (!isToday)
            TextButton(onPressed: () => setState(() => _day = dateOnly(DateTime.now())), child: const Text('Bugün')),
          IconButton(
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'Tarih seç',
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _day,
                firstDate: DateTime(2024),
                lastDate: DateTime(2035),
              );
              if (d != null) setState(() => _day = dateOnly(d));
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Plana ekle',
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _AddPlanSheet(dateKey: key),
        ),
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
        children: [
          _WeekStrip(selected: _day, onSelect: (d) => setState(() => _day = d)),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text(DateFormat('d MMMM y, EEEE').format(_day), style: Theme.of(context).textTheme.titleMedium),
          ),
          if (items.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('$done / ${items.length} tamamlandı',
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        const Spacer(),
                        if (plannedMin > 0) Text('Planlanan: ${fmtDur(plannedMin * 60)}'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(value: done / items.length, minHeight: 8),
                    ),
                  ],
                ),
              ),
            ),
          if (leftover > 0)
            Card(
              color: cs.errorContainer,
              child: ListTile(
                leading: Icon(Icons.move_down, color: cs.onErrorContainer),
                title: Text('Önceki günlerden $leftover tamamlanmamış görev',
                    style: TextStyle(color: cs.onErrorContainer)),
                trailing: TextButton(onPressed: () => s.carryOver(key), child: const Text('Bugüne taşı')),
              ),
            ),
          if (due > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.replay),
                label: Text('Tekrar zamanı gelen $due konuyu plana ekle'),
                onPressed: () {
                  final n = s.addDueToPlan(key);
                  snack(context, n == 0 ? 'Hepsi zaten planda' : '$n konu plana eklendi');
                },
              ),
            ),
          if (items.isEmpty)
            const EmptyHint(icon: Icons.event_available_outlined, text: 'Bu gün için plan yok.\n+ ile görev ekle.'),
          for (final p in items) _PlanTile(item: p),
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
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red,
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) {
        s.deletePlan(item);
        snack(context, 'Görev silindi', action: SnackBarAction(label: 'Geri al', onPressed: () => s.addPlan(item)));
      },
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          leading: Checkbox(value: item.done, onChanged: (_) => s.togglePlan(item)),
          title: Text(
            item.title,
            style: item.done ? const TextStyle(decoration: TextDecoration.lineThrough, color: Colors.grey) : null,
          ),
          subtitle: info.isEmpty ? null : Text(info),
          trailing: topic == null
              ? null
              : IconButton(
                  tooltip: 'Konuyu aç',
                  icon: const Icon(Icons.open_in_new),
                  onPressed: () => push(context, TopicDetailScreen(topicId: topic.id)),
                ),
          onTap: () => s.togglePlan(item),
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
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () => onSelect(DateTime(selected.year, selected.month, selected.day - 7)),
        ),
        for (var i = 0; i < 7; i++)
          Expanded(child: _dayCell(context, DateTime(start.year, start.month, start.day + i))),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: () => onSelect(DateTime(selected.year, selected.month, selected.day + 7)),
        ),
      ],
    );
  }

  Widget _dayCell(BuildContext context, DateTime d) {
    final s = context.read<AppStore>();
    final cs = Theme.of(context).colorScheme;
    final items = s.plansFor(dayKey(d));
    final sel = dayKey(d) == dayKey(selected);
    final today = dayKey(d) == dayKey(DateTime.now());
    final allDone = items.isNotEmpty && items.every((p) => p.done);
    final fg = sel ? cs.onPrimary : cs.onSurface;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => onSelect(d),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: sel ? cs.primary : null,
          borderRadius: BorderRadius.circular(12),
          border: today && !sel ? Border.all(color: cs.primary) : null,
        ),
        child: Column(
          children: [
            Text(DateFormat('E').format(d), style: TextStyle(fontSize: 11, color: fg)),
            Text('${d.day}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: fg)),
            const SizedBox(height: 3),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: items.isEmpty ? Colors.transparent : (allDone ? Colors.green : (sel ? cs.onPrimary : cs.primary)),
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
    final sub = s.subject(_subjectId);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Plana ekle', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Görev',
                hintText: 'Örn. 100 soru çöz, deneme analizi…',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButton<String?>(
              isExpanded: true,
              value: _subjectId,
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Ders seçme (isteğe bağlı)')),
                for (final x in s.subjects) DropdownMenuItem<String?>(value: x.id, child: Text(x.name)),
              ],
              onChanged: (v) => setState(() {
                _subjectId = v;
                _topicId = null;
              }),
            ),
            if (sub != null)
              DropdownButton<String?>(
                isExpanded: true,
                value: _topicId,
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Konu seçme (isteğe bağlı)')),
                  for (final t in sub.topics)
                    DropdownMenuItem<String?>(value: t.id, child: Text(t.title, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _topicId = v),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _min,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Süre (dk, isteğe bağlı)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Ekle')),
          ],
        ),
      ),
    );
  }
}
