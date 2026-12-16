import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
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
        if (trLower(t.title).contains(q) || snippet != null) results.add((t, snippet ?? ''));
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Konu, not veya açıklama ara…', border: InputBorder.none),
          onChanged: (v) => setState(() => _q = v),
        ),
      ),
      body: q.length < 2
          ? const EmptyHint(icon: Icons.search, text: 'En az 2 harf yaz.\nFotoğraflara açıklama eklersen onlar da aranır.')
          : results.isEmpty
              ? const EmptyHint(icon: Icons.search_off, text: 'Sonuç bulunamadı')
              : ListView.builder(
                  itemCount: results.length,
                  itemBuilder: (context, i) {
                    final (t, snippet) = results[i];
                    final sub = s.subject(t.subjectId);
                    return ListTile(
                      leading: Icon(subjectIcon(t.subjectId), color: sub == null ? null : Color(sub.color)),
                      title: Text(t.title),
                      subtitle: Text(
                        snippet.isEmpty ? (sub?.name ?? '') : '${sub?.name ?? ''} · $snippet',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => push(context, TopicDetailScreen(topicId: t.id)),
                    );
                  },
                ),
    );
  }
}
