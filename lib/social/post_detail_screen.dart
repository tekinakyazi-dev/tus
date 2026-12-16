import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'profile_screen.dart';
import 'social_models.dart';
import 'social_service.dart';
import 'social_widgets.dart';

/// Paylaşım + yorumlar.
class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({super.key, required this.post});
  final Post post;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final _c = TextEditingController();
  List<Comment> _comments = [];
  bool _loading = true;
  bool _sending = false;

  SocialService get _svc => context.read<SocialService>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await _svc.comments(widget.post.id);
      if (mounted) {
        setState(() {
          _comments = list;
          _loading = false;
          widget.post.commentCount = list.length;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        snack(context, socialError(e));
      }
    }
  }

  Future<void> _send() async {
    final text = _c.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await _svc.addComment(widget.post.id, text);
      _c.clear();
      FocusScope.of(context).unfocus();
      await _load();
    } catch (e) {
      if (mounted) snack(context, socialError(e));
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final p = context.pal;
    final me = _svc.uid;
    final mineOwner = widget.post.userId == me;

    return Scaffold(
      appBar: AppBar(title: const Text('Paylaşım')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              children: [
                PostCard(post: widget.post, openable: false, onDeleted: () => Navigator.pop(context)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                  child: Text('Yorumlar', style: tt.titleMedium),
                ),
                if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
                if (!_loading && _comments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text('İlk yorumu sen yaz', style: tt.bodySmall, textAlign: TextAlign.center),
                  ),
                for (final c in _comments)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () => push(context, UserProfileScreen(userId: c.userId)),
                          child: Avatar(name: c.username, url: c.avatarUrl, size: 36),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text.rich(TextSpan(children: [
                            TextSpan(text: '${c.username} ', style: tt.titleSmall),
                            TextSpan(text: c.body, style: tt.bodyMedium),
                            TextSpan(text: '  ${timeAgo(c.createdAt)}', style: tt.bodySmall),
                          ])),
                        ),
                        if (c.userId == me || mineOwner)
                          InkWell(
                            borderRadius: BorderRadius.circular(99),
                            onTap: () async {
                              final ok = await confirmDialog(context, 'Yorum silinsin mi?', '');
                              if (!ok) return;
                              try {
                                await _svc.deleteComment(c.id);
                                await _load();
                              } catch (e) {
                                if (context.mounted) snack(context, socialError(e));
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(Icons.delete_outline_rounded, size: 18, color: p.muted),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(color: p.surface, border: Border(top: BorderSide(color: p.border))),
            padding: EdgeInsets.fromLTRB(16, 10, 10, 10 + MediaQuery.of(context).padding.bottom),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _c,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 1000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(hintText: 'Yorum yaz…', counterText: ''),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.arrow_upward_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
