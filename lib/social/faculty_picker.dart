import 'package:flutter/material.dart';

import '../faculty_list.dart';
import '../theme.dart';
import '../widgets.dart';

/// Fakülteyi listeden aratarak seçtirir. Seçilen adı döndürür; "kaldır" için ''.
Future<String?> pickFaculty(BuildContext context, {String? current}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _FacultySheet(current: current),
  );
}

class _FacultySheet extends StatefulWidget {
  const _FacultySheet({this.current});
  final String? current;
  @override
  State<_FacultySheet> createState() => _FacultySheetState();
}

class _FacultySheetState extends State<_FacultySheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final q = trLower(_q.trim());
    final list = kFaculties
        .where((f) => q.isEmpty || trLower(f.name).contains(q) || trLower(f.city).contains(q))
        .toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: Align(alignment: Alignment.centerLeft, child: Text('Fakülteni seç', style: tt.titleLarge)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            autofocus: false,
            onChanged: (v) => setState(() => _q = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Üniversite veya şehir ara',
            ),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Sonuç yok. Başka bir yazımla ya da şehir adıyla dene.',
                      style: tt.bodyMedium, textAlign: TextAlign.center),
                )
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final f = list[i];
                    final sel = f.name == widget.current;
                    return ListTile(
                      leading: const Icon(Icons.account_balance_rounded),
                      title: Text(f.name),
                      subtitle: Text(f.city),
                      trailing: sel ? const Icon(Icons.check_circle_rounded, color: AppColors.primary) : null,
                      onTap: () => Navigator.pop(context, f.name),
                    );
                  },
                ),
        ),
        if (widget.current != null && widget.current!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextButton(onPressed: () => Navigator.pop(context, ''), child: const Text('Fakülteyi kaldır')),
          ),
      ]),
    );
  }
}
