import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import '../widgets.dart';
import 'topic_detail_screen.dart';

/// Konu adlarında, notlarda ve fotoğraf açıklamalarında arama.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final tt = Theme.of(context).textTheme;
    final q = trLower(_q.trim());
    final results = <(Topic, String)>[];
    if (q.length >= 2) {
      for (final t in s.allTopics) {
        String? snippet;
        for (final e in t.entries) {
          if (trLower(e.text).contains(q)) {
            snippet = e.text.replaceAll('\n', ' ');
            break;
          }
        }
        if (trLower(t.title).contains(q) || trLower(t.section ?? '').contains(q) || snippet != null) results.add((t, snippet ?? ''));
      }
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Konu, not veya açıklama ara',
              prefixIcon: Icon(Icons.search_rounded),
              contentPadding: EdgeInsets.symmetric(vertical: 12),
            ),
            onChanged: (v) => setState(() => _q = v),
          ),
        ),
      ),
      body: q.length < 2
          ? const EmptyState(
              icon: Icons.manage_search_rounded,
              title: 'Ne arıyorsun?',
              text: 'En az 2 harf yaz. Fotoğraflara açıklama eklersen onlar da aranır.',
            )
          : results.isEmpty
              ? const EmptyState(icon: Icons.search_off_rounded, title: 'Sonuç bulunamadı')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  itemCount: results.length,
                  itemBuilder: (context, i) {
                    final (t, snippet) = results[i];
                    final sub = s.subject(t.subjectId);
                    return AppCard(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      onTap: () => push(context, TopicDetailScreen(topicId: t.id)),
                      child: Row(
                        children: [
                          IconBadge(subjectIcon(t.subjectId), color: subjectColor(t.subjectId), size: 40),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t.title, style: tt.titleSmall?.copyWith(fontSize: 15)),
                                const SizedBox(height: 2),
                                Text(
                                  snippet.isEmpty ? [sub?.name, t.section].whereType<String>().join(' · ') : snippet,
                                  style: tt.bodySmall,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
